"""Account/device replication. A counter lock serializes pushes for one account."""

from __future__ import annotations

import math
import uuid
from collections import defaultdict
from collections.abc import Mapping, Sequence
from datetime import UTC, datetime, timedelta
from typing import Any, Literal, cast

from pydantic import ValidationError
from sqlalchemy import Table, bindparam, func, or_, select, text, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import clock, errors
from app.core.slugs import slugify
from app.models import (
    Exercise,
    ExerciseSet,
    ExerciseSlugAlias,
    PlannedSet,
    WorkoutSession,
)
from app.schemas.sync import (
    MoveIn,
    MoveOut,
    PullOut,
    PushIn,
    PushOut,
    PushResult,
    SyncSessionOut,
    SyncSetOut,
    WorkoutIn,
    WorkoutOut,
)
from app.services import exercises, sessions, sets
from app.services.locks import lock_user

# These match packages/catalog/tools/rules.py, including its unknown-value defaults.
_MUSCLES = {
    "quadriceps": "Legs",
    "hamstrings": "Legs",
    "calves": "Legs",
    "adductors": "Legs",
    "glutes": "Glutes",
    "abductors": "Glutes",
    "lats": "Back",
    "middle back": "Back",
    "lower back": "Back",
    "traps": "Back",
    "neck": "Back",
    "chest": "Chest",
    "shoulders": "Shoulders",
    "abdominals": "Core",
    "biceps": "Arms",
    "triceps": "Arms",
    "forearms": "Arms",
}
_EQUIPMENT = {
    "barbell": "Barbell",
    "e-z curl bar": "Barbell",
    "dumbbell": "Dumbbell",
    "kettlebells": "Kettlebell",
    "cable": "Cable",
    "machine": "Machine",
    "bands": "Bands",
    "body only": "Bodyweight",
    None: "Bodyweight",
    "medicine ball": "Other",
    "exercise ball": "Other",
    "foam roll": "Other",
    "other": "Other",
}
_SERVER_MUSCLES = {
    "Arms": "biceps",
    "Back": "lats",
    "Chest": "chest",
    "Core": "abdominals",
    "Glutes": "glutes",
    "Legs": "quadriceps",
    "Shoulders": "shoulders",
}
_SERVER_EQUIPMENT = {
    "Bands": "bands",
    "Barbell": "barbell",
    "Bodyweight": "body only",
    "Cable": "cable",
    "Dumbbell": "dumbbell",
    "Kettlebell": "kettlebells",
    "Machine": "machine",
    "Other": "other",
}
# A chat often gives a workout only its day, which is stored as midnight UTC: up to 14 hours from now
# where today has already begun. Migration 0011 and `_PULL` hold the same number.
_AHEAD = timedelta(hours=14)
_APP_KEYS = ("muscle", "equipment", "base_kg", "reps", "hold", "assisted", "seated")
_SESSION_EDIT = ("feel", "notes", "quiet")
_SET_EDIT = ("weight_kg", "reps", "hold_seconds", "rpe", "entered_weight", "entered_unit", "notes")


def _dt(ms: int) -> datetime:
    return datetime.fromtimestamp(ms / 1000, UTC)


def _time(value: datetime | str) -> datetime:
    return value if isinstance(value, datetime) else datetime.fromisoformat(value)


def _ms(value: datetime | str) -> int:
    return round(_time(value).timestamp() * 1000)


def _move(row: Mapping[str, Any]) -> dict[str, Any]:
    app = row["app_move"] or {
        "muscle": _MUSCLES.get(next(iter(row["primary_muscles"]), ""), "Core"),
        "equipment": _EQUIPMENT.get((row["equipment"] or "").lower() or None, "Other"),
        "base_kg": 0,
        "reps": 10,
        "hold": False,
        "assisted": False,
        "seated": False,
    }
    app = {
        **app,
        "muscle": _MUSCLES.get(next(iter(row["primary_muscles"]), ""), "Core"),
        "equipment": _EQUIPMENT.get((row["equipment"] or "").lower() or None, "Other"),
    }
    return {
        "id": row["id"],
        "rev": row["rev"],
        "deleted": row["deleted_at"] is not None,
        "name": row["name"],
        "cues": row["instructions"],
        **app,
    }


# The page and all its contents share one statement snapshot. Several READ COMMITTED
# selects could otherwise return a later row value behind an earlier page cursor.
_PULL = text("""
    WITH workout_revs AS (
        SELECT w.id, greatest(w.rev, coalesce(max(s.rev), 0)) AS rev
        FROM workout_sessions w LEFT JOIN exercise_sets s ON s.session_id=w.id
        WHERE w.user_id=:user_id AND w.sync_ready
        AND w.performed_at <= statement_timestamp() + interval '14 hours'
        GROUP BY w.id
        HAVING count(s.id)>0 OR w.legacy_sets IS NOT NULL OR w.legacy_volume_kg IS NOT NULL
    ), stream AS (
        SELECT 'workout' AS kind, id, rev FROM workout_revs WHERE rev>:after
        UNION ALL
        SELECT 'move', id, rev FROM exercises WHERE created_by_user_id=:user_id AND rev>:after
    ), candidates AS (
        SELECT * FROM stream ORDER BY rev LIMIT :lookahead
    ), page AS (
        SELECT * FROM candidates ORDER BY rev LIMIT :limit
    ), page_sets AS (
        SELECT s.* FROM exercise_sets s JOIN page p ON p.kind='workout' AND p.id=s.session_id
    ), page_moves AS (
        SELECT e.* FROM exercises e WHERE e.created_by_user_id=:user_id AND
        (e.id IN (SELECT id FROM page WHERE kind='move') OR
         e.id IN (SELECT exercise_id FROM page_sets))
    )
    SELECT 'page' AS kind, to_jsonb(p) AS data FROM candidates p
    UNION ALL SELECT 'session', to_jsonb(w) FROM workout_sessions w
        JOIN page p ON p.kind='workout' AND p.id=w.id
    UNION ALL SELECT 'set', to_jsonb(s) FROM page_sets s
    UNION ALL SELECT 'exercise', to_jsonb(e) FROM exercises e WHERE
        e.id IN (SELECT exercise_id FROM page_sets) OR e.id IN (SELECT id FROM page_moves)
""")


async def pull(db: AsyncSession, user_id: uuid.UUID, after: int = 0, limit: int = 50) -> PullOut:
    if not 0 <= after <= 9223372036854775807 or not 1 <= limit <= 100:
        raise errors.validation("invalid sync cursor or limit")
    ready = (
        WorkoutSession.user_id == user_id,
        WorkoutSession.sync_ready.is_(False),
        WorkoutSession.performed_at <= func.statement_timestamp() + _AHEAD,
    )
    if (await db.execute(select(WorkoutSession.id).where(*ready).limit(1))).first():
        # Eligibility changing with time must not hide a workout behind an old cursor.
        await lock_user(db, user_id)
        await db.execute(update(WorkoutSession).where(*ready).values(sync_ready=True))
        await db.flush()
    rows = (
        await db.execute(
            _PULL,
            {
                "user_id": user_id,
                "after": after,
                "limit": limit,
                "lookahead": limit + 1,
            },
        )
    ).all()
    grouped: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for kind, data in rows:
        grouped[kind].append(data)
    page = sorted(grouped["page"], key=lambda r: r["rev"])
    covered = page[:limit]
    catalogue = {r["id"]: r for r in grouped["exercise"]}
    moves = [
        MoveOut.model_validate(_move(r))
        for r in catalogue.values()
        if r["created_by_user_id"] == str(user_id)
    ]
    moves.sort(key=lambda m: m.rev)
    by_session: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in grouped["set"]:
        by_session[row["session_id"]].append(row)
    workouts = []
    headers = {r["id"]: r for r in grouped["session"]}
    for event in covered:
        if event["kind"] != "workout":
            continue
        row = headers[event["id"]]
        children = by_session[row["id"]]
        children.sort(
            key=lambda s: (
                s["seq"] is None,
                s["seq"] or 0,
                _time(s["created_at"]),
                s["set_number"],
                s["id"],
            )
        )
        next_block = max((s["block"] for s in children if s["block"] is not None), default=-1) + 1
        blocks: dict[str, int] = {}
        for child in children:
            if child["block"] is not None:
                blocks.setdefault(child["exercise_id"], child["block"])
        next_seq = max((s["seq"] for s in children if s["seq"] is not None), default=-1) + 1
        wire_sets = []
        for child in children:
            ex = catalogue[child["exercise_id"]]
            if child["exercise_id"] not in blocks:
                blocks[child["exercise_id"]] = next_block
                next_block += 1
            seq = child["seq"]
            if seq is None:
                seq = next_seq
                next_seq += 1
            wire_sets.append(
                SyncSetOut(
                    id=child["id"],
                    rev=child["rev"],
                    deleted=child["deleted_at"] is not None,
                    exercise=f"custom-{ex['id']}" if ex["created_by_user_id"] else ex["slug"],
                    block=(
                        child["block"]
                        if child["block"] is not None
                        else blocks[child["exercise_id"]]
                    ),
                    seq=seq,
                    done_at=_ms(child["done_at"] or child["created_at"]),
                    local_day=child["local_day"],
                    weight_kg=child["weight_kg"] or 0,
                    reps=child["reps"],
                    hold_seconds=child["hold_seconds"],
                    rpe=child["rpe"],
                    entered_weight=child["entered_weight"],
                    entered_unit=child["entered_unit"],
                    notes=child["notes"],
                )
            )
        start = _time(row["performed_at"])
        day, hour = row["local_day"], row["local_hour"]
        if start.astimezone(UTC).time().isoformat() == "00:00:00":
            day = day or start.astimezone(UTC).date()
            hour = hour if hour is not None else 12
        end = row["ended_at"] or max((s.done_at for s in wire_sets), default=_ms(start))
        end_ms = end if isinstance(end, int) else _ms(end)
        header = SyncSessionOut(
            id=row["id"],
            rev=row["rev"],
            deleted=row["deleted_at"] is not None,
            started_at=_ms(start),
            ended_at=max(_ms(start), end_ms),
            time_zone=row["time_zone"],
            local_day=day,
            local_hour=hour,
            title=row["title"],
            quiet=row["quiet"],
            feel=row["feel"],
            source=row["source"] or "import",
            legacy_sets=row["legacy_sets"],
            legacy_volume_kg=row["legacy_volume_kg"],
            notes=row["notes"],
        )
        workouts.append(WorkoutOut(id=header.id, session=header, sets=wire_sets))
    return PullOut(
        moves=moves,
        workouts=workouts,
        next=covered[-1]["rev"] if covered else after,
        more=len(page) > limit,
    )


async def _insert(db: AsyncSession, table: Table, rows: list[dict[str, Any]]) -> set[uuid.UUID]:
    if not rows:
        return set()
    return set(
        (
            await db.execute(
                pg_insert(table).on_conflict_do_nothing().returning(table.c.id),
                # One order for everyone: two accounts sending the same ids can't wait on each other.
                sorted(rows, key=lambda r: r["id"]),
            )
        ).scalars()
    )


async def _update(db: AsyncSession, table: Table, rows: list[dict[str, Any]]) -> None:
    # Group by shape so cascaded tombstones and ordinary edits can share bulk writes.
    groups: dict[tuple[str, ...], list[dict[str, Any]]] = defaultdict(list)
    for row in rows:
        groups[tuple(sorted(k for k in row if k != "id"))].append(row)
    for keys, batch in groups.items():
        stmt = (
            update(table)
            .where(table.c.id == bindparam("_id"))
            .values({key: bindparam(key) for key in keys})
        )
        await db.execute(stmt, [{"_id": r["id"], **{key: r[key] for key in keys}} for r in batch])


def _deleted(old: Mapping[str, Any] | None, deleted: bool, now: datetime) -> datetime | None:
    return ((old["deleted_at"] if old else None) or now) if deleted else None


def _same(old: Mapping[str, Any], values: Mapping[str, Any]) -> bool:
    # Numeric columns arrive as Decimal; wire numbers arrive as float.
    return all(
        float(old[k]) == v if isinstance(v, float) and old[k] is not None else old[k] == v
        for k, v in values.items()
    )


def _keep_finer(old: Mapping[str, Any], values: dict[str, Any]) -> None:
    """A phone shows RPE in half steps and a hold without reps. Sent back as shown, neither is an edit."""
    if old["rpe"] is not None and values["rpe"] is not None:
        # The same rounding as `Rpe.snap` on the phone.
        if math.floor(float(old["rpe"]) * 2 + 0.5) / 2 == values["rpe"]:
            values["rpe"] = float(old["rpe"])
    if old["hold_seconds"] is not None and values["hold_seconds"] is not None:
        if values["reps"] is None:
            values["reps"] = old["reps"]


async def push(
    db: AsyncSession, user_id: uuid.UUID, moves: Sequence[MoveIn], workouts: Sequence[WorkoutIn]
) -> PushOut:
    try:
        payload = PushIn(moves=list(moves), workouts=list(workouts))
    except ValidationError as exc:
        raise errors.validation("Invalid sync batch") from exc
    # Lock before reading any training row. All pushers see the preceding commit.
    await lock_user(db, user_id)
    et, wt, st = (cast(Table, model.__table__) for model in (Exercise, WorkoutSession, ExerciseSet))
    incoming_moves = {m.id for m in payload.moves}
    exercise_rows = (
        (
            await db.execute(
                select(et).where(
                    or_(
                        et.c.created_by_user_id.is_(None),
                        et.c.created_by_user_id == user_id,
                        et.c.id.in_(incoming_moves),
                    )
                )
            )
        )
        .mappings()
        .all()
    )
    exs = {r["id"]: dict(r) for r in exercise_rows}
    aliases = (
        await db.execute(
            select(ExerciseSlugAlias.slug, ExerciseSlugAlias.exercise_id).where(
                ExerciseSlugAlias.created_by_user_id.is_(None)
            )
        )
    ).all()
    workout_ids = {w.id for w in payload.workouts}
    set_ids = {s.id for w in payload.workouts for s in w.sets}
    headers = {
        r["id"]: dict(r)
        for r in (await db.execute(select(wt).where(wt.c.id.in_(workout_ids)))).mappings()
    }
    children = {
        r["id"]: dict(r)
        for r in (
            await db.execute(
                select(st).where(or_(st.c.session_id.in_(workout_ids), st.c.id.in_(set_ids)))
            )
        ).mappings()
    }
    now = clock.now()
    results: list[PushResult] = []

    def result(
        kind: Literal["move", "session", "set"],
        row_id: uuid.UUID,
        status: Literal["ok", "conflict", "rejected"] = "ok",
        reason: Literal["id_taken", "unknown_exercise", "no_session"] | None = None,
    ) -> None:
        results.append(PushResult(kind=kind, id=row_id, status=status, reason=reason))

    occupied = {r["slug"] for r in exercise_rows if r["created_by_user_id"] in (None, user_id)}
    new_moves: list[dict[str, Any]] = []
    changed_moves: list[dict[str, Any]] = []
    old_slugs: list[dict[str, Any]] = []
    row: Any
    values: dict[str, Any]
    for move in payload.moves:
        old = exs.get(move.id)
        if old is not None and old["created_by_user_id"] != user_id:
            result("move", move.id, "rejected", "id_taken")
            continue
        if old is not None:
            current = _move(old)
            sent = move.model_dump(exclude={"base_rev"})
            current.pop("rev")
            if move.base_rev != old["rev"] and current != sent:
                result("move", move.id, "conflict")
                continue
            if current == sent:
                result("move", move.id)
                continue
        # A name with no Latin letter or digit is fine on a phone, and must not hold up the whole batch.
        slug = (
            old["slug"]
            if old and old["name"] == move.name
            else slugify(move.name) or f"move-{move.id.hex[:8]}"
        )
        if slug in occupied and (old is None or slug != old["slug"]):
            stem = slug
            length = 8
            slug = f"{stem}-{move.id.hex[:length]}"
            while slug in occupied:
                length += 4
                slug = f"{stem}-{move.id.hex[:length]}"
                if length > 32:
                    slug += f"-{len(occupied)}"
                    break
        occupied.add(slug)
        shown = _move(old) if old else {}
        values = {
            "id": move.id,
            "name": move.name,
            "slug": slug,
            # The phone's groups are coarser than a chat's: "triceps, forearms" reads as Arms there.
            "primary_muscles": (
                old["primary_muscles"]
                if old and shown["muscle"] == move.muscle
                else [_SERVER_MUSCLES[move.muscle]]
            ),
            "equipment": (
                old["equipment"]
                if old and shown["equipment"] == move.equipment
                else _SERVER_EQUIPMENT[move.equipment]
            ),
            "instructions": move.cues,
            "app_move": {k: getattr(move, k) for k in _APP_KEYS},
            "deleted_at": _deleted(old, move.deleted, now),
        }
        if old:
            changed_moves.append(values)
            if slug != old["slug"]:
                old_slugs.append(
                    {"exercise_id": move.id, "created_by_user_id": user_id, "slug": old["slug"]}
                )
            exs[move.id].update(values)
        else:
            values.update(
                created_by_user_id=user_id, source=exercises._CUSTOM_SOURCE, client_key=str(move.id)
            )
            new_moves.append(values)
            exs[move.id] = values
        result("move", move.id)
    inserted_moves = await _insert(db, et, new_moves)
    for row in new_moves:
        if row["id"] not in inserted_moves:
            exs.pop(row["id"], None)
            next(r for r in results if r.kind == "move" and r.id == row["id"]).status = "rejected"
    for r in results:
        if r.status == "rejected":
            r.reason = "id_taken"
    await _update(db, et, changed_moves)
    await exercises.remember_slugs(db, old_slugs)

    new_headers, changed_headers = [], []
    rejected_sessions: set[uuid.UUID] = set()
    deleted_sessions: set[uuid.UUID] = set()
    for workout in payload.workouts:
        row = workout.session
        old = headers.get(workout.id)
        if old is not None and old["user_id"] != user_id:
            rejected_sessions.add(workout.id)
            if row:
                result("session", row.id, "rejected", "id_taken")
            continue
        if row is None:
            continue
        values = {key: getattr(row, key) for key in _SESSION_EDIT}
        values["deleted_at"] = _deleted(old, row.deleted, now)
        if old:
            if row.base_rev != old["rev"] and not _same(old, values):
                result("session", row.id, "conflict")
                continue
            if not _same(old, values):
                changed_headers.append({"id": row.id, **values})
            headers[row.id].update(values)
        else:
            values.update(
                id=row.id,
                user_id=user_id,
                client_key=str(row.id),
                performed_at=_dt(row.started_at),
                ended_at=_dt(row.ended_at),
                duration_minutes=sessions._duration_minutes(_dt(row.started_at), _dt(row.ended_at)),
                title=row.title,
                time_zone=row.time_zone,
                local_day=row.local_day,
                local_hour=row.local_hour,
                source=row.source,
                legacy_sets=row.legacy_sets,
                legacy_volume_kg=row.legacy_volume_kg,
            )
            new_headers.append(values)
            headers[row.id] = values
        if row.deleted:
            deleted_sessions.add(row.id)
        result("session", row.id)
    inserted_headers = await _insert(db, wt, new_headers)
    for row in new_headers:
        if row["id"] not in inserted_headers:
            rejected_sessions.add(row["id"])
            for r in results:
                if r.kind == "session" and r.id == row["id"]:
                    r.status, r.reason = "rejected", "id_taken"
    await _update(db, wt, changed_headers)
    globals_by_slug = {
        r["slug"]: r["id"]
        for r in exs.values()
        if r.get("created_by_user_id") is None and r.get("deleted_at") is None
    }
    for alias, exercise_id in aliases:
        if exercise_id in exs and exs[exercise_id]["deleted_at"] is None:
            globals_by_slug.setdefault(alias, exercise_id)
    new_sets, changed_sets = [], []
    touched: set[uuid.UUID] = set()
    for workout in payload.workouts:
        header = headers.get(workout.id)
        for row in workout.sets:
            old = children.get(row.id)
            if old and (old["user_id"] != user_id or old["session_id"] != workout.id):
                result("set", row.id, "rejected", "id_taken")
                continue
            if header is None or workout.id in rejected_sessions:
                result("set", row.id, "rejected", "no_session")
                continue
            exercise_id = globals_by_slug.get(row.exercise)
            if row.exercise.startswith("custom-"):
                try:
                    candidate = uuid.UUID(row.exercise[7:])
                except ValueError:
                    candidate = None
                if candidate in exs and exs[candidate]["created_by_user_id"] == user_id:
                    exercise_id = candidate
            if exercise_id is None:
                result("set", row.id, "rejected", "unknown_exercise")
                continue
            values = {key: getattr(row, key) for key in _SET_EDIT}
            values["deleted_at"] = _deleted(old, row.deleted, now)
            if old:
                _keep_finer(old, values)
                if row.base_rev != old["rev"] and not _same(old, values):
                    result("set", row.id, "conflict")
                    continue
                if not _same(old, values):
                    changed_sets.append({"id": row.id, **values})
                    touched.add(old["exercise_id"])
                children[row.id].update(values)
            else:
                values.update(
                    id=row.id,
                    user_id=user_id,
                    session_id=workout.id,
                    exercise_id=exercise_id,
                    client_key=str(row.id),
                    set_number=row.set_number,
                    block=row.block,
                    seq=row.seq,
                    done_at=_dt(row.done_at),
                    local_day=row.local_day,
                    is_backfill=header.get("source") == "backfill",
                )
                new_sets.append(values)
                children[row.id] = values
                touched.add(exercise_id)
            result("set", row.id)
    # A deleted header keeps every child deleted, including ones arriving in this batch.
    tombstones = []
    for child in children.values():
        parent = headers.get(child["session_id"])
        if (
            child["session_id"] not in rejected_sessions
            and child["user_id"] == user_id
            and parent
            and parent["deleted_at"] is not None
            and child["deleted_at"] is None
        ):
            child["deleted_at"] = now
            tombstones.append({"id": child["id"], "deleted_at": now})
            touched.add(child["exercise_id"])
    inserted_sets = await _insert(db, st, new_sets)
    for row in new_sets:
        if row["id"] not in inserted_sets:
            for r in results:
                if r.kind == "set" and r.id == row["id"]:
                    r.status, r.reason = "rejected", "id_taken"
    await _update(db, st, changed_sets)
    failed_sets = {row["id"] for row in new_sets} - inserted_sets
    await _update(db, st, [r for r in tombstones if r["id"] not in failed_sets])
    if deleted_sessions:
        await db.execute(
            update(PlannedSet)
            .where(
                PlannedSet.user_id == user_id,
                PlannedSet.session_id.in_(deleted_sessions),
                PlannedSet.deleted_at.is_(None),
            )
            .values(deleted_at=now)
        )
    await db.flush()
    for exercise_id in sorted(touched):
        await sets.recompute(db, user_id=user_id, exercise_id=exercise_id)
    await db.flush()
    # Triggers own rev. Never consult an ORM attribute after a write or lazy-refresh it.
    revisions: dict[tuple[str, uuid.UUID], int] = {}
    for kind, table, owner, ids in (
        ("move", et, et.c.created_by_user_id, incoming_moves),
        ("session", wt, wt.c.user_id, workout_ids),
        ("set", st, st.c.user_id, set_ids),
    ):
        for row_id, rev in await db.execute(
            select(table.c.id, table.c.rev).where(owner == user_id, table.c.id.in_(ids))
        ):
            revisions[kind, row_id] = rev
    for r in results:
        if r.status in {"ok", "conflict"}:
            r.rev = revisions.get((r.kind, r.id))
    return PushOut(results=results)
