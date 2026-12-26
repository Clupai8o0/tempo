"""Pytest checks for catalogue v1 artefacts and selection rules."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import pytest

_REPO = Path(__file__).resolve().parents[3]
_API = _REPO / "apps" / "api"
_V1 = Path(__file__).resolve().parents[1] / "v1"
_CACHE = Path(__file__).resolve().parents[1] / ".cache" / "exercises.json"
_BUILD = Path(__file__).resolve().parent / "build.py"

sys.path.insert(0, str(_REPO))
sys.path.insert(0, str(_API))

from packages.catalog.tools import rules, selection

MUSCLES = set(rules.MUSCLES)
EQUIPMENT = set(rules.EQUIPMENT_ENUM)
KINDS = set(rules.KINDS)
PATTERNS = set(rules.PATTERNS)
LOADS = set(rules.LOAD_ORDER)
KITS = set(rules.KIT_ORDER)
LEVELS = {"beginner", "intermediate", "expert"}

MOVE_FIELDS = (
    "slug",
    "name",
    "short",
    "source_id",
    "muscle",
    "primary",
    "secondary",
    "equipment",
    "kind",
    "pattern",
    "level",
    "mechanic",
    "force",
    "hold",
    "reps",
    "base_kg",
    "assisted",
    "cues",
    "loads",
    "seated",
    "kit",
    "staple",
)

STRONGER_FULL_GYM = (
    "barbell-full-squat",
    "barbell-bench-press-medium-grip",
    "barbell-deadlift",
    "bent-over-barbell-row",
)


def _load_json(name: str) -> dict:
    return json.loads((_V1 / name).read_text(encoding="utf-8"))


@pytest.fixture(scope="module")
def moves_doc() -> dict:
    return _load_json("moves.json")


@pytest.fixture(scope="module")
def moves(moves_doc: dict) -> dict[str, dict]:
    return {m["slug"]: m for m in moves_doc["moves"]}


def test_moves_count_and_order(moves_doc: dict) -> None:
    assert moves_doc["count"] == 873
    assert len(moves_doc["moves"]) == 873
    slugs = [m["slug"] for m in moves_doc["moves"]]
    assert slugs == sorted(slugs)
    assert len(slugs) == len(set(slugs))


def test_move_fields(moves_doc: dict) -> None:
    for move in moves_doc["moves"]:
        keys = list(move.keys())
        assert keys == list(MOVE_FIELDS)
        assert move["muscle"] in MUSCLES
        assert move["equipment"] in EQUIPMENT
        assert move["kind"] in KINDS
        assert move["pattern"] in PATTERNS
        assert move["level"] in LEVELS
        assert isinstance(move["hold"], bool)
        assert isinstance(move["assisted"], bool)
        assert isinstance(move["staple"], bool)
        assert isinstance(move["seated"], bool)
        assert move["base_kg"] >= 0
        if move["hold"]:
            assert 1 <= move["reps"] <= 300
        else:
            assert 1 <= move["reps"] <= 100
        assert "Full gym" in move["kit"]
        assert all(k in KITS for k in move["kit"])
        assert all(x in LOADS for x in move["loads"])
        ordered = [x for x in rules.LOAD_ORDER if x in move["loads"]]
        assert move["loads"] == ordered
        assert 2 <= len(move["cues"]) <= 4
        for cue in move["cues"]:
            assert 1 <= len(cue) <= 120
            assert "\u2014" not in cue


def test_written_cues_cover_every_move(moves: dict[str, dict]) -> None:
    written = rules.written_cues()
    missing = [s for s in moves if s not in rules.ANDROID_OVERRIDES and s not in written]
    assert not missing, missing[:10]
    assert set(written) <= set(moves)
    for slug, cues in written.items():
        assert 2 <= len(cues) <= 4, slug
        assert moves[slug]["cues"] == cues or slug in rules.ANDROID_OVERRIDES
        for cue in cues:
            assert 1 <= len(cue) <= 50, (slug, cue)
            assert not cue.endswith((".", "...")), (slug, cue)
            assert "—" not in cue and "–" not in cue, (slug, cue)
            assert cue == cue.strip(), (slug, cue)


def test_android_ids(moves: dict[str, dict]) -> None:
    doc = _load_json("android_ids.json")
    for slug in doc["ids"].values():
        assert slug in moves


def test_android_overrides(moves: dict[str, dict]) -> None:
    squat = moves["barbell-full-squat"]
    assert squat["base_kg"] == 20
    assert squat["reps"] == 5
    assert squat["muscle"] == "Legs"
    plank = moves["plank"]
    assert plank["hold"] is True
    assert plank["reps"] == 45


def test_first_weights_suit_a_beginner(moves: dict[str, dict]) -> None:
    """D48. The nine loaded moves Android has too must keep these numbers in both apps."""
    shared = {
        "squat": 20,
        "deadlift": 40,
        "swing": 12,
        "press": 8,
        "bench": 20,
        "rdl": 30,
        "row": 20,
        "curl": 6,
        "hipthrust": 30,
    }
    ids = _load_json("android_ids.json")["ids"]
    for short, kg in shared.items():
        assert moves[ids[short]]["base_kg"] == kg, short
    most = {"Barbell": 40, "Dumbbell": 8, "Kettlebell": 12, "Cable": 20, "Machine": 40, "Other": 40}
    for slug, move in moves.items():
        assert move["base_kg"] <= most.get(move["equipment"], 0), slug


def test_fixture_selection(moves: dict[str, dict]) -> None:
    for fn, runner in (
        (
            "starter_plan.json",
            lambda inp: selection.starter_plan(moves, inp["goal"], inp["kit"]),
        ),
        (
            "swaps.json",
            lambda inp: selection.swaps(
                moves,
                inp["slug"],
                inp["kit"],
                exclude=tuple(inp.get("exclude") or []),
                area=inp.get("area"),
                limit=inp.get("limit", 8),
            ),
        ),
        (
            "hurt.json",
            lambda inp: selection.hurt_apply(moves, inp["items"], inp["area"], inp["kit"]),
        ),
    ):
        doc = _load_json(fn)
        names = [c["name"] for c in doc["cases"]]
        assert len(names) == len(set(names))
        for case in doc["cases"]:
            assert runner(case["in"]) == case["out"]


def test_starter_plan_stronger_full_gym(moves: dict[str, dict]) -> None:
    plan = selection.starter_plan(moves, "stronger", ["Full gym"])
    slugs = [i["slug"] for i in plan["items"]]
    assert len(slugs) == 4
    assert len(set(slugs)) == 4
    assert slugs == list(STRONGER_FULL_GYM)


def test_swaps_invariants(moves: dict[str, dict]) -> None:
    for case in _load_json("swaps.json")["cases"]:
        inp = case["in"]
        out = case["out"]
        target = moves[inp["slug"]]
        exclude = set(inp.get("exclude") or [])
        area = inp.get("area")
        for slug in out:
            assert slug != inp["slug"]
            assert slug not in exclude
            m = moves[slug]
            assert selection.fits(m, inp["kit"])
            assert m["kind"] == target["kind"]
            if area:
                assert area not in m["loads"]


def test_hurt_invariants(moves: dict[str, dict]) -> None:
    for case in _load_json("hurt.json")["cases"]:
        area = case["in"]["area"]
        for item in case["out"]["items"]:
            assert area not in moves[item["slug"]]["loads"]


def test_starter_plan_items_fit(moves: dict[str, dict]) -> None:
    for case in _load_json("starter_plan.json")["cases"]:
        kit = case["in"]["kit"]
        for item in case["out"]["items"]:
            m = moves[item["slug"]]
            assert selection.fits(m, kit)
            assert m["kind"] == "strength"


@pytest.mark.skipif(not _CACHE.is_file(), reason="cache missing")
def test_rebuild_byte_identical() -> None:
    paths = [
        _V1 / "moves.json",
        _V1 / "android_ids.json",
        _V1 / "starter_plan.json",
        _V1 / "swaps.json",
        _V1 / "hurt.json",
        _V1 / "manifest.json",
    ]
    before = {p: p.read_bytes() for p in paths}
    subprocess.run(
        [
            "uv",
            "run",
            "--project",
            str(_REPO / "scripts"),
            "python",
            str(_BUILD),
            "--source",
            str(_CACHE),
        ],
        check=True,
        cwd=_REPO,
    )
    for p in paths:
        assert p.read_bytes() == before[p], f"rebuild changed {p.name}"


def test_name_terms_match_word_starts(moves: dict[str, dict]) -> None:
    # "row" must not match "prowler"; "ring" must not match "hamstring".
    assert "Back" not in moves["prowler-sprint"]["loads"]
    assert "No equipment" in moves["hamstring-stretch"]["kit"]
    assert moves["upright-barbell-row"]["pattern"] == "raise"


def test_starter_plans_skip_expert_moves(moves: dict[str, dict]) -> None:
    for goal in ("stronger", "well", "skill", "back"):
        for kit in sorted(KITS):
            plan = selection.starter_plan(moves, goal, [kit])
            assert all(moves[i["slug"]]["level"] != "expert" for i in plan["items"])


def test_swaps_skip_odd_patterns_and_holds(moves: dict[str, dict]) -> None:
    for slug in ("pullups", "barbell-full-squat", "barbell-deadlift"):
        for kit in (["Full gym"], ["No equipment"]):
            for s in selection.swaps(moves, slug, kit, limit=20):
                assert not moves[s]["hold"]
                assert moves[s]["pattern"] not in ("other", "stretch")


def test_hurt_never_duplicates_a_move(moves: dict[str, dict]) -> None:
    plan = selection.starter_plan(moves, "stronger", ["Full gym"])
    for area in sorted(LOADS):
        out = selection.hurt_apply(moves, plan["items"], area, ["Full gym"])
        slugs = [i["slug"] for i in out["items"]]
        assert len(slugs) == len(set(slugs))
        assert len(out["changes"]) == len(plan["items"])


def test_no_equipment_needs_no_gear(moves: dict[str, dict]) -> None:
    for slug in (
        "crunch-legs-on-exercise-ball",
        "gorilla-chin-crunch",
        "wind-sprints",
        "decline-crunch",
    ):
        assert "No equipment" not in moves[slug]["kit"], slug
    assert moves["trap-bar-deadlift"]["base_kg"] > 0


def test_hurt_always_leaves_a_move(moves: dict[str, dict]) -> None:
    for slug in ("pullups", "barbell-full-squat", "barbell-bench-press-medium-grip"):
        for area in sorted(LOADS):
            out = selection.hurt_apply(moves, [{"slug": slug, "sets": 3}], area, ["Full gym"])
            assert out["items"], (slug, area)
            assert all(area not in moves[i["slug"]]["loads"] for i in out["items"])
