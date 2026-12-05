"""Reference selection rules for starter plans, swaps, and hurt (pure functions)."""

from __future__ import annotations

from typing import Any

LEVEL_RANK = {"beginner": 0, "intermediate": 1, "expert": 2}

EQUIPMENT_PREF: dict[str, list[str]] = {
    "stronger": [
        "Barbell",
        "Dumbbell",
        "Machine",
        "Cable",
        "Kettlebell",
        "Bodyweight",
        "Bands",
        "Other",
    ],
    "well": [
        "Kettlebell",
        "Bodyweight",
        "Dumbbell",
        "Cable",
        "Bands",
        "Machine",
        "Barbell",
        "Other",
    ],
    "skill": [
        "Bodyweight",
        "Kettlebell",
        "Dumbbell",
        "Barbell",
        "Bands",
        "Cable",
        "Machine",
        "Other",
    ],
    "back": [
        "Bodyweight",
        "Dumbbell",
        "Kettlebell",
        "Bands",
        "Cable",
        "Machine",
        "Barbell",
        "Other",
    ],
}

SIBLING_PATTERNS: dict[str, str] = {
    "squat": "lunge",
    "lunge": "squat",
    "hinge": "bridge",
    "bridge": "hinge",
    "push_h": "push_v",
    "push_v": "push_h",
    "pull_h": "pull_v",
    "pull_v": "pull_h",
    "curl": "extend",
    "extend": "curl",
}

NEAR_MUSCLE: dict[str, set[str]] = {
    "Legs": {"Glutes"},
    "Glutes": {"Legs"},
    "Back": {"Arms"},
    "Chest": {"Shoulders", "Arms"},
    "Shoulders": {"Chest"},
    "Arms": {"Back", "Chest"},
    "Core": {"Glutes"},
}


# Muscle a starter slot aims at (None = any). Keeps triceps dips out of the chest slot.
SLOT_MUSCLE: dict[str, str | None] = {
    "squat": "Legs",
    "lunge": "Legs",
    "hinge": None,
    "bridge": "Glutes",
    "push_h": "Chest",
    "push_v": "Shoulders",
    "pull_h": "Back",
    "pull_v": "Back",
    "core": "Core",
    "curl": "Arms",
    "extend": "Arms",
}

# Patterns that never stand in for a different pattern in swaps.
SWAP_ONLY_SAME: frozenset[str] = frozenset({"other", "stretch"})


def fits(move: dict[str, Any], kit: list[str]) -> bool:
    if "Seated setup" in kit:
        return bool(move.get("seated"))
    if "Full gym" in kit:
        return True
    move_kit = move.get("kit") or []
    return any(k in move_kit for k in kit)


def _equip_index(goal: str, equipment: str) -> int:
    prefs = EQUIPMENT_PREF.get(goal, EQUIPMENT_PREF["back"])
    try:
        return prefs.index(equipment)
    except ValueError:
        return len(prefs)


def _starter_slots(goal: str, kit: list[str]) -> list[str]:
    if "Seated setup" in kit:
        return ["push_v", "pull_h", "curl", "push_h"]
    slots = {
        "stronger": ["squat", "push_h", "hinge", "pull_h"],
        "well": ["core", "hinge", "push_h", "pull_h"],
        "skill": ["pull_v", "hinge", "push_v", "push_h"],
        "back": ["push_h", "core", "hinge", "push_v"],
    }
    return slots.get(goal, slots["back"])


def _rank_move(move: dict[str, Any], goal: str, slot: str | None = None) -> tuple[Any, ...]:
    want = SLOT_MUSCLE.get(slot) if slot else None
    return (
        not move.get("staple", False),
        want is not None and move.get("muscle") != want,
        _equip_index(goal, move.get("equipment", "Other")),
        LEVEL_RANK.get(move.get("level", "beginner"), 0),
        move["slug"],
    )


def _pick_for_slot(
    moves: dict[str, dict[str, Any]],
    kit: list[str],
    goal: str,
    pattern: str,
    picked: set[str],
    *,
    allow_hold: bool,
    sibling_tried: bool = False,
) -> str | None:
    candidates: list[dict[str, Any]] = []
    for move in moves.values():
        if move["slug"] in picked:
            continue
        if move.get("kind") != "strength" or move.get("level") == "expert":
            continue
        if not fits(move, kit):
            continue
        if move.get("pattern") != pattern:
            continue
        if move.get("hold") and not allow_hold:
            continue
        candidates.append(move)
    if candidates:
        return min(candidates, key=lambda m: _rank_move(m, goal, pattern))["slug"]

    if not sibling_tried:
        sibling = SIBLING_PATTERNS.get(pattern)
        if sibling:
            return _pick_for_slot(
                moves,
                kit,
                goal,
                sibling,
                picked,
                allow_hold=allow_hold,
                sibling_tried=True,
            )
    return None


def starter_plan(
    moves: dict[str, dict[str, Any]],
    goal: str,
    kit: list[str],
) -> dict[str, Any]:
    if goal not in ("stronger", "well", "skill", "back"):
        goal = "back"
    slots = _starter_slots(goal, kit)
    picked: set[str] = set()
    items: list[dict[str, Any]] = []
    for slot in slots:
        allow_hold = slot == "core"
        slug = _pick_for_slot(moves, kit, goal, slot, picked, allow_hold=allow_hold)
        if slug:
            picked.add(slug)
            items.append({"slug": slug, "sets": 3})

    while len(items) < 4:
        pool = [
            m
            for m in moves.values()
            if m.get("kind") == "strength"
            and m.get("level") != "expert"
            and m["slug"] not in picked
            and fits(m, kit)
        ]
        if not pool:
            break
        best = min(pool, key=lambda m: _rank_move(m, goal))
        picked.add(best["slug"])
        items.append({"slug": best["slug"], "sets": 3})

    name = "Full body, easy" if goal == "back" else "Full body"
    return {"name": name, "items": items[:4]}


def _muscle_near(a: str, b: str) -> bool:
    return b in NEAR_MUSCLE.get(a, set())


# Hinges and bridges train the back of the body as one: a deadlift (Back) and an RDL (Legs) match.
POSTERIOR = frozenset({"Legs", "Back", "Glutes"})


def _muscle_group(move: dict[str, Any]) -> str:
    if move["pattern"] in ("hinge", "bridge") and move["muscle"] in POSTERIOR:
        return "Posterior"
    return move["muscle"]


def _swap_bucket(target: dict[str, Any], candidate: dict[str, Any]) -> int | None:
    """0 same pattern and muscle, 1 same pattern, 2 sibling pattern, 3 same muscle, 4 near."""
    same_pattern = candidate["pattern"] == target["pattern"]
    same_muscle = _muscle_group(target) == _muscle_group(candidate)
    if same_pattern and same_muscle:
        return 0
    if same_pattern:
        return 1
    if candidate["pattern"] in SWAP_ONLY_SAME:
        return None
    if candidate.get("hold") and not target.get("hold"):
        return None
    if SIBLING_PATTERNS.get(target["pattern"]) == candidate["pattern"]:
        return 2
    if same_muscle:
        return 3
    if _muscle_near(target["muscle"], candidate["muscle"]):
        return 4
    return None


def swaps(
    moves: dict[str, dict[str, Any]],
    slug: str,
    kit: list[str],
    exclude: tuple[str, ...] | list[str] = (),
    area: str | None = None,
    limit: int = 8,
) -> list[str]:
    target = moves.get(slug)
    if not target:
        return []
    exclude_set = set(exclude)
    ranked: list[tuple[tuple[Any, ...], str]] = []
    target_level = LEVEL_RANK.get(target.get("level", "beginner"), 0)
    for move in moves.values():
        s = move["slug"]
        if s == slug or s in exclude_set:
            continue
        if not fits(move, kit):
            continue
        if move.get("kind") != target.get("kind"):
            continue
        if area and area in (move.get("loads") or []):
            continue
        bucket = _swap_bucket(target, move)
        if bucket is None or (area and bucket > 3):
            continue
        level_diff = abs(LEVEL_RANK.get(move.get("level", "beginner"), 0) - target_level)
        equip_diff = move.get("equipment") != target.get("equipment")
        ranked.append(
            (
                (
                    bucket,
                    not move.get("staple", False),
                    level_diff,
                    equip_diff,
                    s,
                ),
                s,
            )
        )
    ranked.sort(key=lambda x: x[0])
    return [s for _, s in ranked[:limit]]


def hurt_apply(
    moves: dict[str, dict[str, Any]],
    items: list[dict[str, Any]],
    area: str,
    kit: list[str],
) -> dict[str, Any]:
    out_items: list[dict[str, Any]] = []
    changes: list[dict[str, Any]] = []
    used: set[str] = {item["slug"] for item in items}

    for item in items:
        slug = item["slug"]
        sets = item.get("sets", 3)
        move = moves.get(slug)
        if move is None:
            changes.append({"from": slug, "to": None, "kind": "removed"})
            continue
        if area not in (move.get("loads") or []):
            out_items.append({"slug": slug, "sets": sets})
            changes.append({"from": slug, "to": slug, "kind": "kept"})
            continue
        replacement = swaps(moves, slug, kit, exclude=tuple(used), area=area, limit=1)
        if replacement:
            new_slug = replacement[0]
            used.add(new_slug)
            out_items.append({"slug": new_slug, "sets": sets})
            changes.append({"from": slug, "to": new_slug, "kind": "swap"})
        else:
            changes.append({"from": slug, "to": None, "kind": "removed"})

    if not out_items:
        fallback = _hurt_fallback(moves, area, kit)
        if fallback:
            out_items.append({"slug": fallback, "sets": 3})

    return {"items": out_items, "changes": changes}


def _hurt_fallback(moves: dict[str, dict[str, Any]], area: str, kit: list[str]) -> str | None:
    candidates = [
        m
        for m in moves.values()
        if m.get("staple")
        and m.get("pattern") == "core"
        and area not in (m.get("loads") or [])
        and fits(m, kit)
    ]
    if not candidates:
        return None
    return min(candidates, key=lambda m: (not m.get("hold"), m["slug"]))["slug"]
