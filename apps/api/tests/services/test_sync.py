"""Device sync rules, cross-writer revisions, and bounded query counts."""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import Coroutine
from datetime import UTC, date, datetime, timedelta
from typing import Any

import pytest
from app.core.db import make_asyncpg_url
from app.core.errors import ServiceError
from app.models import (
    Exercise,
    ExerciseSet,
    ExerciseSlugAlias,
    OAuthRefreshToken,
    PersonalRecord,
    PlannedSet,
    User,
    UserSync,
    WorkoutSession,
)
from app.schemas.sync import MoveIn, SessionIn, SetIn, WorkoutIn
from app.services import corrections, exercises, oauth, plans, sessions, sets, sync, users
from app.services.locks import lock_user
from sqlalchemy import delete, event, func, select, text, update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from tests._factories import (
    make_custom_exercise,
    make_global_exercise,
    make_planned_set,
    make_session,
    make_user,
)

START = 1767225600000  # 2026-01-01 at midnight UTC.


def move(**changes: Any) -> MoveIn:
    return MoveIn.model_validate(
        {
            "id": str(uuid.uuid4()),
            "name": "My row",
            "muscle": "Back",
            "equipment": "Cable",
            "cues": ["Pull slowly"],
            **changes,
        }
    )


def head(row: WorkoutIn) -> SessionIn:
    assert row.session is not None
    return row.session


def workout(*, count: int = 1, exercise: str = "bench-press", **changes: Any) -> WorkoutIn:
    row_id = uuid.uuid4()
    return WorkoutIn(
        id=row_id,
        session=SessionIn(
            id=row_id, started_at=START, ended_at=START + 3600000, source="live", **changes
        ),
        sets=[
            SetIn(
                id=uuid.uuid4(),
                exercise=exercise,
                block=0,
                seq=i,
                done_at=START + i * 60000,
                set_number=i + 1,
                weight_kg=50,
                reps=5,
            )
            for i in range(count)
        ],
    )


async def send(
    db: AsyncSession, user_id: uuid.UUID, *workouts: WorkoutIn, moves: list[MoveIn] | None = None
) -> Any:
    return await sync.push(db, user_id, moves or [], list(workouts))


async def revisions(db: AsyncSession, user_id: uuid.UUID) -> int:
    return (await db.execute(select(UserSync.rev).where(UserSync.user_id == user_id))).scalar_one()


async def test_roundtrip_moves_slug_collision_rename_and_chat_defaults(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session, slug="my-row")
    own = move()
    reply = await send(db_session, user.id, workout(exercise=f"custom-{own.id}"), moves=[own])
    assert [r.status for r in reply.results] == ["ok", "ok", "ok"]
    row = (await db_session.execute(select(Exercise).where(Exercise.id == own.id))).scalar_one()
    assert row.slug == f"my-row-{own.id.hex[:8]}"
    assert row.primary_muscles == ["lats"] and row.equipment == "cable"
    assert row.instructions == own.cues and row.source == "custom" and row.client_key == str(own.id)
    page = await sync.pull(db_session, user.id)
    assert page.moves[0].id == own.id and page.workouts[0].sets[0].exercise == f"custom-{own.id}"
    renamed = own.model_copy(update={"name": "My renamed row", "base_rev": reply.results[0].rev})
    await send(db_session, user.id, moves=[renamed])
    resolved = await exercises.resolve_ref(db_session, user_id=user.id, ref=row.slug)
    assert resolved.id == own.id
    alias = (await db_session.execute(select(ExerciseSlugAlias.slug))).scalar_one()
    assert alias == f"my-row-{own.id.hex[:8]}"
    chat = await exercises.create_custom(
        db_session,
        user_id=user.id,
        name="Chat curl",
        primary_muscles=["triceps"],
        equipment="e-z curl bar",
    )
    page = await sync.pull(db_session, user.id)
    derived = next(m for m in page.moves if m.id == chat.id)
    assert (derived.muscle, derived.equipment, derived.base_kg, derived.reps) == (
        "Arms",
        "Barbell",
        0,
        10,
    )
    assert not derived.hold and not derived.assisted and not derived.seated

    await exercises.update_custom(
        db_session,
        user_id=user.id,
        exercise_id=own.id,
        changes={"equipment": "dumbbell", "primary_muscles": ["chest"]},
    )
    corrected = next(m for m in (await sync.pull(db_session, user.id)).moves if m.id == own.id)
    assert (corrected.muscle, corrected.equipment) == ("Chest", "Dumbbell")


async def test_pull_reads_legacy_content_beyond_device_input_limits(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    own = await exercises.create_custom(
        db_session, user_id=user.id, name="Chat move", instructions=["cue"] * 21
    )
    training = await sessions.create(
        db_session,
        user_id=user.id,
        performed_at=datetime(1965, 1, 1, tzinfo=UTC),
        title="",
        notes="x" * 5001,
    )
    await sets.log_set(
        db_session,
        user_id=user.id,
        session_id=training.id,
        exercise_id=own.id,
        set_number=1,
        reps=5,
        notes="y" * 5001,
    )
    page = await sync.pull(db_session, user.id)
    assert len(page.moves[0].cues) == 21
    assert len(page.workouts[0].session.notes or "") == 5001
    assert len(page.workouts[0].sets[0].notes or "") == 5001
    assert page.workouts[0].session.started_at < 0
    # The phone can correct any of it and send the rest back as it came.
    moves = [
        MoveIn(**{**m.model_dump(exclude={"rev"}), "reps": 8}, base_rev=m.rev) for m in page.moves
    ]
    header = page.workouts[0].session.model_dump(exclude={"rev"})
    entry = page.workouts[0].sets[0].model_dump(exclude={"rev"})
    back = WorkoutIn(
        id=training.id,
        session=SessionIn(**{**header, "quiet": True}, base_rev=page.workouts[0].session.rev),
        sets=[SetIn(**{**entry, "reps": 6}, base_rev=page.workouts[0].sets[0].rev, set_number=1)],
    )
    reply = await send(db_session, user.id, back, moves=moves)
    assert [r.status for r in reply.results] == ["ok", "ok", "ok"]


async def test_deleted_workout_survives_purge_for_an_offline_device(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    training = workout()
    await send(db_session, user.id, training)
    cursor = (await sync.pull(db_session, user.id)).next
    await oauth._issue_token_pair(
        db_session,
        user_id=user.id,
        client_id=oauth.APP_CLIENT_ID,
        scope="workouts.read workouts.write",
        resource="https://api.example.com/mcp",
    )
    # Signed out since, but the phone still has the workout and its place in the stream.
    await db_session.execute(update(OAuthRefreshToken).values(revoked_at=datetime.now(UTC)))
    now = datetime.now(UTC)
    await sessions.delete(
        db_session, user_id=user.id, session_id=training.id, at=now - timedelta(days=40)
    )
    report = await corrections.purge(db_session, user_id=user.id, older_than_days=30, now=now)
    assert report.total == 0
    page = await sync.pull(db_session, user.id, cursor)
    assert page.workouts[0].session.deleted and page.workouts[0].sets[0].deleted


async def test_a_name_without_latin_letters_syncs(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    own = move(name="スクワット")
    reply = await send(db_session, user.id, moves=[own])
    assert reply.results[0].status == "ok"
    row = (await db_session.execute(select(Exercise).where(Exercise.id == own.id))).scalar_one()
    assert row.name == "スクワット" and row.slug == f"move-{own.id.hex[:8]}"


async def test_renaming_on_the_phone_keeps_a_chats_finer_muscles(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    chat = await exercises.create_custom(
        db_session,
        user_id=user.id,
        name="Rope thing",
        primary_muscles=["triceps", "forearms"],
        equipment="e-z curl bar",
    )
    seen = (await sync.pull(db_session, user.id)).moves[0]
    assert (seen.muscle, seen.equipment) == ("Arms", "Barbell")
    sent = MoveIn(
        **seen.model_dump(exclude={"rev", "name"}), name="Rope pushdown", base_rev=seen.rev
    )
    reply = await send(db_session, user.id, moves=[sent])
    await db_session.refresh(chat)
    assert (chat.name, chat.primary_muscles, chat.equipment) == (
        "Rope pushdown",
        ["triceps", "forearms"],
        "e-z curl bar",
    )
    moved = sent.model_copy(update={"muscle": "Back", "base_rev": reply.results[0].rev})
    await send(db_session, user.id, moves=[moved])
    await db_session.refresh(chat)
    assert chat.primary_muscles == ["lats"] and chat.equipment == "e-z curl bar"


async def test_chat_corrections_leave_no_stale_pounds_or_day(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session, slug="bench-press")
    work = workout(time_zone="Australia/Melbourne", local_day="2026-01-01", local_hour=11)
    work.sets[0].weight_kg, work.sets[0].entered_weight, work.sets[0].entered_unit = (
        45.36,
        100,
        "lb",
    )
    await send(db_session, user.id, work)

    await sets.update_set(
        db_session, user_id=user.id, set_id=work.sets[0].id, changes={"reps": 6, "weight_kg": 45.36}
    )
    kept = (await sync.pull(db_session, user.id)).workouts[0].sets[0]
    assert (kept.entered_weight, kept.entered_unit) == (100, "lb")
    await sets.update_set(
        db_session, user_id=user.id, set_id=work.sets[0].id, changes={"weight_kg": 60}
    )
    await sessions.update(
        db_session,
        user_id=user.id,
        session_id=work.id,
        changes={"performed_at": datetime(2026, 1, 3, 20, tzinfo=UTC)},
    )
    seen = (await sync.pull(db_session, user.id)).workouts[0]
    assert seen.sets[0].weight_kg == 60 and seen.sets[0].entered_unit is None
    assert seen.sets[0].entered_weight is None
    assert seen.sets[0].local_day is None
    assert seen.sets[0].done_at == int(datetime(2026, 1, 3, 20, tzinfo=UTC).timestamp() * 1000)
    # Unknown again: the phone reads them off the new start, in the workout's own time zone.
    assert seen.session.local_day is None and seen.session.local_hour is None
    assert seen.session.time_zone == "Australia/Melbourne"


async def test_a_phone_does_not_round_what_a_chat_logged(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session, slug="bench-press")
    body = workout()
    await send(db_session, user.id, body)
    sent = body.sets[0]
    await db_session.execute(
        update(ExerciseSet)
        .where(ExerciseSet.id == sent.id)
        .values(reps=3, hold_seconds=45, rpe=7.4)
    )

    async def push(**changes: Any) -> tuple[str, Any]:
        saved = (await sync.pull(db_session, user.id)).workouts[0].sets[0]
        shown = {"reps": None, "hold_seconds": 45, "rpe": 7.5, "base_rev": saved.rev}
        row = sent.model_copy(update={**shown, **changes})
        reply = await send(db_session, user.id, WorkoutIn(id=body.id, sets=[row]))
        after = (await sync.pull(db_session, user.id)).workouts[0].sets[0]
        return reply.results[0].status, after

    for changes in ({"deleted": True}, {"deleted": False}, {"weight_kg": 55.0}):
        status, row = await push(**changes)
        assert status == "ok" and (row.reps, row.hold_seconds, row.rpe) == (3, 45, 7.4)
    assert row.weight_kg == 55
    assert (await push(base_rev=1))[0] == "conflict"
    assert (await push(rpe=8.0))[1].rpe == 8
    assert (await push(rpe=None))[1].rpe is None


async def test_a_chat_rename_keeps_the_name_a_phone_gave_meanwhile(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    own = move(name="First name")
    await send(db_session, user.id, moves=[own])
    looked_up = await exercises.resolve_ref(db_session, user_id=user.id, ref="first-name")
    # What another connection's rename leaves behind: the row moved on, the loaded object did not.
    await db_session.execute(
        update(Exercise)
        .where(Exercise.id == own.id)
        .values(name="Second name", slug="second-name")
        .execution_options(synchronize_session=False)
    )
    assert looked_up.slug == "first-name"
    await exercises.update_custom(
        db_session, user_id=user.id, exercise_id=own.id, changes={"name": "Third name"}
    )
    found = await exercises.resolve_ref(db_session, user_id=user.id, ref="second-name")
    assert found.id == own.id and found.slug == "third-name"


async def test_foreign_ids_reject_without_changing_rows(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    other = await make_user(db_session, email="other@example.com")
    ex = await make_custom_exercise(db_session, user_id=other.id, name="Private", slug="private")
    foreign = workout(exercise=f"custom-{ex.id}")
    await send(db_session, other.id, foreign)
    before = await revisions(db_session, other.id)
    reply = await send(db_session, user.id, foreign, moves=[move(id=ex.id)])
    assert [(r.kind, r.status, r.reason, r.rev) for r in reply.results] == [
        ("move", "rejected", "id_taken", None),
        ("session", "rejected", "id_taken", None),
        ("set", "rejected", "id_taken", None),
    ]
    assert await revisions(db_session, other.id) == before
    assert await revisions(db_session, user.id) == 0


async def test_set_id_cannot_move_to_another_session(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    first, second = workout(), workout(count=0, legacy_sets=1)
    await send(db_session, user.id, first, second)
    stolen = second.model_copy(update={"session": None, "sets": first.sets})
    before = await revisions(db_session, user.id)
    reply = await send(db_session, user.id, stolen)
    assert reply.results[0].reason == "id_taken"
    assert await revisions(db_session, user.id) == before


async def test_stale_conflicts_and_idempotent_retries(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    own, training = move(), workout()
    initial = await send(db_session, user.id, training, moves=[own])
    before = await revisions(db_session, user.id)
    retry = await send(db_session, user.id, training, moves=[own])
    assert all(r.status == "ok" for r in retry.results)
    assert await revisions(db_session, user.id) == before
    stale = training.model_copy(deep=True)
    head(stale).notes = "different"
    stale.sets[0].weight_kg = 100
    reply = await send(
        db_session, user.id, stale, moves=[own.model_copy(update={"name": "Different"})]
    )
    assert all(r.status == "conflict" for r in reply.results)
    assert await revisions(db_session, user.id) == before
    head(stale).base_rev = initial.results[1].rev
    stale.sets[0].base_rev = initial.results[2].rev
    # Timing, title, ordering and exercise identity stay with their original writer.
    head(stale).started_at += 60000
    head(stale).ended_at += 60000
    head(stale).title = "Ignored"
    stale.sets[0].seq = 77
    changed = await send(db_session, user.id, stale)
    assert all(r.status == "ok" for r in changed.results)
    page = await sync.pull(db_session, user.id)
    assert page.workouts[0].session.started_at == START
    assert page.workouts[0].session.title is None
    assert page.workouts[0].session.notes == "different"
    assert page.workouts[0].sets[0].seq == 0
    assert page.workouts[0].sets[0].weight_kg == 100


async def test_unknown_exercise_missing_session_and_global_alias(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    ex = await make_global_exercise(db_session)
    db_session.add(ExerciseSlugAlias(exercise_id=ex.id, slug="old-bench"))
    await db_session.flush()
    missing, unknown, alias = workout(), workout(exercise="missing"), workout(exercise="old-bench")
    missing.session = None
    result = await send(db_session, user.id, missing, unknown, alias)
    by_id = {r.id: r for r in result.results}
    assert by_id[missing.sets[0].id].reason == "no_session"
    assert by_id[unknown.sets[0].id].reason == "unknown_exercise"
    assert by_id[alias.sets[0].id].status == "ok"
    assert (await sync.pull(db_session, user.id)).workouts[0].sets[0].exercise == ex.slug


async def test_130_workouts_page_without_gaps_or_repeats(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    rows = [workout() for _ in range(130)]
    await send(db_session, user.id, *rows[:100])
    await send(db_session, user.id, *rows[100:])
    seen: list[uuid.UUID] = []
    cursor, sizes = 0, []
    while True:
        page = await sync.pull(db_session, user.id, cursor, 50)
        assert page.next > cursor
        cursor = page.next
        seen.extend(w.id for w in page.workouts)
        sizes.append(len(page.workouts))
        if not page.more:
            break
    assert sizes == [50, 50, 30]
    assert len(set(seen)) == 130 and set(seen) == {r.id for r in rows}
    empty = await sync.pull(db_session, user.id, cursor, 50)
    assert empty.next == cursor and not empty.more and not empty.workouts


async def test_future_workout_gets_a_fresh_revision_when_it_becomes_visible(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    future = datetime.now(UTC) + timedelta(hours=14, seconds=2)
    ms = round(future.timestamp() * 1000)
    hidden = workout()
    head(hidden).started_at = ms
    head(hidden).ended_at = ms
    hidden.sets[0].done_at = ms
    visible = workout()
    await send(db_session, user.id, hidden, visible)
    first = await sync.pull(db_session, user.id)
    assert [w.id for w in first.workouts] == [visible.id]
    until = future - timedelta(hours=14) - datetime.now(UTC)
    await asyncio.sleep(max(0, until.total_seconds()) + 0.02)
    second = await sync.pull(db_session, user.id, first.next)
    assert [w.id for w in second.workouts] == [hidden.id]
    assert second.next > first.next
    again = await sync.pull(db_session, user.id, second.next)
    assert not again.workouts and again.next == second.next


async def test_todays_date_alone_arrives_where_today_began_before_utc(
    db_session: AsyncSession,
) -> None:
    """Midnight UTC is still ahead during a morning in Melbourne, and the workout is already done."""
    user = await make_user(db_session)
    ex = await make_global_exercise(db_session)
    ahead = await make_session(
        db_session, user_id=user.id, performed_at=datetime.now(UTC) + timedelta(hours=3)
    )
    await sets.log_set(
        db_session, user_id=user.id, session_id=ahead.id, exercise_id=ex.id, set_number=1, reps=5
    )
    assert [w.id for w in (await sync.pull(db_session, user.id)).workouts] == [ahead.id]


async def test_mixed_stream_uses_highest_workout_rev_and_includes_old_customs(
    db_session: AsyncSession,
) -> None:
    user = await make_user(db_session)
    own = move()
    first, second = workout(exercise=f"custom-{own.id}"), workout(exercise=f"custom-{own.id}")
    await send(db_session, user.id, first, second, moves=[own])
    await db_session.execute(
        update(ExerciseSet).where(ExerciseSet.id == first.sets[0].id).values(notes="latest")
    )
    pages, cursor = [], 0
    while True:
        page = await sync.pull(db_session, user.id, cursor, 1)
        pages.append(page)
        cursor = page.next
        if not page.more:
            break
    assert [w.id for p in pages for w in p.workouts] == [second.id, first.id]
    assert all(own.id in {m.id for m in p.moves} for p in pages if p.workouts)


async def test_mcp_writer_defaults_midnight_and_unsent_plans(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    ex = await make_global_exercise(db_session)
    training = await sessions.create(
        db_session, user_id=user.id, performed_at=datetime(2026, 1, 1, tzinfo=UTC)
    )
    await make_session(db_session, user_id=user.id)
    future = await make_session(
        db_session, user_id=user.id, performed_at=datetime.now(UTC) + timedelta(days=1)
    )
    await make_planned_set(db_session, user_id=user.id, session_id=future.id, exercise_id=ex.id)
    await sets.log_set(
        db_session, user_id=user.id, session_id=training.id, exercise_id=ex.id, set_number=1, reps=5
    )
    page = await sync.pull(db_session, user.id)
    assert len(page.workouts) == 1
    row = page.workouts[0]
    assert row.session.local_day == date(2026, 1, 1) and row.session.local_hour == 12
    assert row.session.time_zone is None
    assert row.sets[0].block == 0 and row.sets[0].seq == 0 and row.sets[0].done_at > 0
    assert row.sets[0].weight_kg == 0
    before = page.next
    await sets.log_set(
        db_session, user_id=user.id, session_id=training.id, exercise_id=ex.id, set_number=2, reps=6
    )
    assert (await sync.pull(db_session, user.id, before)).workouts[0].id == training.id


async def test_records_delete_and_selective_restore(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    ex = await make_global_exercise(db_session)
    training = workout(count=2)
    original = await send(db_session, user.id, training)
    line = await make_planned_set(
        db_session, user_id=user.id, session_id=training.id, exercise_id=ex.id
    )
    assert (
        await db_session.execute(
            select(PersonalRecord.value).where(PersonalRecord.pr_type == "weight")
        )
    ).scalar_one() == 50
    head(training).base_rev = original.results[0].rev
    head(training).deleted = True
    deleted = await send(db_session, user.id, training.model_copy(update={"sets": []}))
    page = await sync.pull(db_session, user.id)
    assert page.workouts[0].session.deleted and all(s.deleted for s in page.workouts[0].sets)
    assert (
        await db_session.execute(select(func.count()).select_from(PersonalRecord))
    ).scalar_one() == 0
    assert (
        await db_session.execute(select(PlannedSet.deleted_at).where(PlannedSet.id == line.id))
    ).scalar_one() is not None
    head(training).base_rev = deleted.results[0].rev
    head(training).deleted = False
    restored_set = page.workouts[0].sets[0]
    live = next(s for s in training.sets if s.id == restored_set.id)
    live.base_rev = restored_set.rev
    live.weight_kg = 75
    await send(db_session, user.id, training.model_copy(update={"sets": [live]}))
    final = await sync.pull(db_session, user.id)
    assert sum(not s.deleted for s in final.workouts[0].sets) == 1
    assert (
        await db_session.execute(
            select(PersonalRecord.value).where(PersonalRecord.pr_type == "weight")
        )
    ).scalar_one() == 75
    header = (await db_session.execute(select(WorkoutSession.duration_minutes))).scalar_one()
    assert header == 60


async def test_large_push_and_pull_have_bounded_selects(db_session: AsyncSession) -> None:
    user = await make_user(db_session)
    await make_global_exercise(db_session)
    batch = [workout(count=20) for _ in range(100)]
    statements: list[str] = []

    def count(
        _conn: Any, _cursor: Any, statement: str, _params: Any, _context: Any, _many: bool
    ) -> None:
        if statement.lstrip().upper().startswith(("SELECT", "WITH")):
            statements.append(statement)

    engine = db_session.get_bind()
    event.listen(engine, "before_cursor_execute", count)
    try:
        await send(db_session, user.id, *batch)
        assert len(statements) <= 14, len(statements)
        statements.clear()
        page = await sync.pull(db_session, user.id, 0, 100)
        assert len(page.workouts) == 100 and sum(len(w.sets) for w in page.workouts) == 2000
        assert len(statements) == 2
    finally:
        event.remove(engine, "before_cursor_execute", count)


async def test_two_real_connections_serialize_conflicting_pushers(_migrated_db: str) -> None:
    url, args = make_asyncpg_url(_migrated_db)
    engine = create_async_engine(url, connect_args=args)
    maker = async_sessionmaker(engine, expire_on_commit=False)
    user_id = uuid.uuid4()
    exercise_id = uuid.uuid4()
    training = workout(exercise=f"sync-{exercise_id}")
    try:
        async with maker() as seed:
            seed.add(User(id=user_id, email=f"{user_id}@test.local", google_sub=str(user_id)))
            seed.add(Exercise(id=exercise_id, name="Concurrent", slug=f"sync-{exercise_id}"))
            await seed.commit()
            initial = await send(seed, user_id, training)
            await seed.commit()
        async with maker() as first, maker() as second:
            a = training.model_copy(deep=True)
            head(a).base_rev = initial.results[0].rev
            head(a).notes = "first"
            a.sets = []
            b = a.model_copy(deep=True)
            head(b).notes = "second"
            first_result = await send(first, user_id, a)
            second_pid = (await second.execute(text("SELECT pg_backend_pid()"))).scalar_one()
            task = asyncio.create_task(send(second, user_id, b))
            async with asyncio.timeout(5):
                while not (  # noqa: ASYNC110 - observe a database lock across two connections
                    await first.execute(
                        text("SELECT cardinality(pg_blocking_pids(:pid))"), {"pid": second_pid}
                    )
                ).scalar_one():
                    await asyncio.sleep(0.01)
            assert not task.done()
            await first.commit()
            second_result = await task
            await second.commit()
            assert first_result.results[0].status == "ok"
            assert second_result.results[0].status == "conflict"
            assert first_result.results[0].rev == second_result.results[0].rev
    finally:
        async with maker() as cleanup:
            await cleanup.execute(delete(User).where(User.id == user_id))
            await cleanup.execute(delete(Exercise).where(Exercise.id == exercise_id))
            await cleanup.commit()
        await engine.dispose()


@pytest.mark.parametrize("writer", ["session", "set", "move", "completion", "log"])
async def test_chat_writer_and_push_use_the_same_lock_order(_migrated_db: str, writer: str) -> None:
    url, args = make_asyncpg_url(_migrated_db)
    engine = create_async_engine(url, connect_args=args)
    maker = async_sessionmaker(engine, expire_on_commit=False)
    user_id = uuid.uuid4()
    own = move()
    training = workout(exercise=f"custom-{own.id}")
    try:
        async with maker() as seed:
            seed.add(User(id=user_id, email=f"{user_id}@test.local", google_sub=str(user_id)))
            await seed.commit()
            initial = await send(seed, user_id, training, moves=[own])
            line = await make_planned_set(
                seed, user_id=user_id, session_id=training.id, exercise_id=own.id, set_number=2
            )
            line_id = line.id
            await seed.commit()
        async with maker() as first, maker() as second:
            await lock_user(first, user_id)
            second_pid = (await second.execute(text("SELECT pg_backend_pid()"))).scalar_one()
            pending: Coroutine[Any, Any, object]
            moves: list[MoveIn]
            if writer == "session":
                pending = sessions.update(
                    second, user_id=user_id, session_id=training.id, changes={"notes": "chat"}
                )
                head(training).base_rev = initial.results[1].rev
                head(training).notes = "phone"
                batch, moves = [training.model_copy(update={"sets": []})], []
            elif writer == "set":
                pending = sets.update_set(
                    second, user_id=user_id, set_id=training.sets[0].id, changes={"notes": "chat"}
                )
                training.sets[0].base_rev = initial.results[2].rev
                training.sets[0].notes = "phone"
                batch, moves = [training.model_copy(update={"session": None})], []
            elif writer == "move":
                pending = exercises.update_custom(
                    second, user_id=user_id, exercise_id=own.id, changes={"name": "Chat name"}
                )
                batch, moves = [], [
                    own.model_copy(
                        update={"base_rev": initial.results[0].rev, "name": "Phone name"}
                    )
                ]
            else:
                pending = (
                    plans.complete(second, user_id=user_id, planned_set_id=line_id, reps=5)
                    if writer == "completion"
                    else sets.log_set(
                        second,
                        user_id=user_id,
                        session_id=training.id,
                        exercise_id=own.id,
                        set_number=2,
                        reps=5,
                    )
                )
                head(training).base_rev = initial.results[1].rev
                head(training).deleted = True
                batch, moves = [training.model_copy(update={"sets": []})], []
            task = asyncio.create_task(pending)
            async with asyncio.timeout(5):
                while not (  # noqa: ASYNC110 - inspect a database lock
                    await first.execute(
                        text("SELECT cardinality(pg_blocking_pids(:pid))"), {"pid": second_pid}
                    )
                ).scalar_one():
                    await asyncio.sleep(0.01)
            async with asyncio.timeout(5):
                result = await sync.push(first, user_id, moves, batch)
                assert all(r.status == "ok" for r in result.results)
                await first.commit()
                if writer in {"completion", "log"}:
                    with pytest.raises(ServiceError) as caught:
                        await task
                    assert caught.value.status_code == 404
                else:
                    await task
                await second.commit()
    finally:
        async with maker() as cleanup:
            await users.delete_account(cleanup, user_id)
            await cleanup.commit()
        await engine.dispose()
