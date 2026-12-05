"""Build catalogue v1 JSON artefacts (offline, deterministic)."""

from __future__ import annotations

import argparse
import asyncio
import json
import sys
from collections import Counter
from pathlib import Path
from typing import Any

_REPO = Path(__file__).resolve().parents[3]
_API = _REPO / "apps" / "api"
_OUT = Path(__file__).resolve().parents[1] / "v1"
sys.path.insert(0, str(_REPO))
sys.path.insert(0, str(_API))

from app.catalog import dataset

from packages.catalog.tools import rules, selection

SOURCE_PIN = f"{dataset.SOURCE}@b0eed061e1c8"

SINGLE_KITS = [
    "Full gym",
    "Home dumbbells",
    "Bands",
    "No equipment",
    "Seated setup",
]
GOALS = ("stronger", "well", "skill", "back", "x")
SWAP_KITS = ["Full gym", "Home dumbbells", "No equipment", "Seated setup"]
AREAS = ("Knee", "Back", "Shoulder", "Elbow", "Wrist", "Hip", "Ankle", "Neck")


def _write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, indent=2, ensure_ascii=False, sort_keys=False)
    path.write_text(text + "\n", encoding="utf-8")


async def _load_raw(source: Path | None) -> list[dict[str, object]]:
    if source is not None:
        return list(json.loads(source.read_text(encoding="utf-8")))
    return await dataset.fetch_dataset()


def _moves_dict(moves: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    return {m["slug"]: m for m in moves}


def _starter_fixtures(moves: dict[str, dict[str, Any]]) -> dict[str, Any]:
    cases: list[dict[str, Any]] = []
    kit_variants = [[k] for k in SINGLE_KITS] + [
        ["Home dumbbells", "Bands"],
        ["Full gym", "Seated setup"],
        [],
    ]
    for goal in GOALS:
        for kit in kit_variants:
            name = f"starter_{goal}_{'_'.join(k.replace(' ', '') for k in kit) or 'empty'}"
            out = selection.starter_plan(moves, goal, kit)
            cases.append({"name": name, "in": {"goal": goal, "kit": kit}, "out": out})
    return {
        "fn": "starter_plan",
        "version": 1,
        "source": "catalog-v1",
        "cases": cases,
    }


def _swaps_fixtures(moves: dict[str, dict[str, Any]]) -> dict[str, Any]:
    cases: list[dict[str, Any]] = []
    for android_id in rules.ANDROID_ID_ORDER:
        slug = rules.ANDROID_ID_TO_SLUG[android_id]
        for kit in SWAP_KITS:
            name = f"swap_{android_id}_{kit.replace(' ', '')}"
            inp = {"slug": slug, "kit": [kit], "exclude": [], "area": None, "limit": 8}
            cases.append(
                {
                    "name": name,
                    "in": inp,
                    "out": selection.swaps(moves, slug, [kit], exclude=(), area=None, limit=8),
                }
            )
        for area in AREAS:
            name = f"swap_{android_id}_area_{area}"
            inp = {
                "slug": slug,
                "kit": ["Full gym"],
                "exclude": [],
                "area": area,
                "limit": 8,
            }
            cases.append(
                {
                    "name": name,
                    "in": inp,
                    "out": selection.swaps(
                        moves, slug, ["Full gym"], exclude=(), area=area, limit=8
                    ),
                }
            )
    exclude_cases = [
        ("squat", "barbell-full-squat", ("barbell-front-squat",)),
        ("bench", "barbell-bench-press-medium-grip", ("dumbbell-bench-press",)),
        ("pullup", "pullups", ("chin-up", "wide-grip-lat-pulldown")),
    ]
    for label, slug, ex in exclude_cases:
        name = f"swap_exclude_{label}"
        inp = {
            "slug": slug,
            "kit": ["Full gym"],
            "exclude": list(ex),
            "area": None,
            "limit": 8,
        }
        cases.append(
            {
                "name": name,
                "in": inp,
                "out": selection.swaps(moves, slug, ["Full gym"], exclude=ex, area=None, limit=8),
            }
        )
    return {"fn": "swaps", "version": 1, "source": "catalog-v1", "cases": cases}


def _hurt_fixtures(moves: dict[str, dict[str, Any]]) -> dict[str, Any]:
    cases: list[dict[str, Any]] = []
    stronger = selection.starter_plan(moves, "stronger", ["Full gym"])["items"]
    back_plan = selection.starter_plan(moves, "back", ["Full gym"])["items"]
    for area in AREAS:
        for plan_name, items in (("stronger", stronger), ("back", back_plan)):
            for kit in ("Full gym", "No equipment"):
                name = f"hurt_{area}_{plan_name}_{kit.replace(' ', '')}"
                inp = {"items": items, "area": area, "kit": [kit]}
                cases.append(
                    {
                        "name": name,
                        "in": inp,
                        "out": selection.hurt_apply(moves, items, area, [kit]),
                    }
                )
    all_load_items = [{"slug": "barbell-full-squat", "sets": 3}]
    cases.append(
        {
            "name": "hurt_knee_all_load_fallback",
            "in": {"items": all_load_items, "area": "Knee", "kit": ["Full gym"]},
            "out": selection.hurt_apply(moves, all_load_items, "Knee", ["Full gym"]),
        }
    )
    return {"fn": "hurt", "version": 1, "source": "catalog-v1", "cases": cases}


def _print_summary(moves: list[dict[str, Any]], cue_stats: dict[str, int]) -> None:
    pat = Counter(m["pattern"] for m in moves)
    kind = Counter(m["kind"] for m in moves)
    equip = Counter(m["equipment"] for m in moves)
    print(f"moves: {len(moves)}")
    print("patterns:", dict(sorted(pat.items())))
    print("kinds:", dict(sorted(kind.items())))
    print("equipment:", dict(sorted(equip.items())))
    print(
        f"cues cut: {cue_stats['cues_cut']}, fallback cues used on {cue_stats['fallback_cues']} moves"
    )


async def run(args: argparse.Namespace) -> int:
    raw = await _load_raw(args.source)
    records = dataset.parse_dataset(raw)
    rules.verify_staples_and_android(records)
    moves, cue_stats = rules.build_moves(records)
    move_map = _moves_dict(moves)

    moves_doc = {
        "version": 1,
        "source": SOURCE_PIN,
        "count": len(moves),
        "moves": moves,
    }
    android_doc = {
        "version": 1,
        "ids": {k: rules.ANDROID_ID_TO_SLUG[k] for k in rules.ANDROID_ID_ORDER},
    }
    starter_doc = _starter_fixtures(move_map)
    swaps_doc = _swaps_fixtures(move_map)
    hurt_doc = _hurt_fixtures(move_map)
    manifest = {
        "version": 1,
        "files": {
            "moves.json": len(moves),
            "android_ids.json": len(rules.ANDROID_ID_TO_SLUG),
            "starter_plan.json": len(starter_doc["cases"]),
            "swaps.json": len(swaps_doc["cases"]),
            "hurt.json": len(hurt_doc["cases"]),
        },
    }

    _write_json(_OUT / "moves.json", moves_doc)
    _write_json(_OUT / "android_ids.json", android_doc)
    _write_json(_OUT / "starter_plan.json", starter_doc)
    _write_json(_OUT / "swaps.json", swaps_doc)
    _write_json(_OUT / "hurt.json", hurt_doc)
    _write_json(_OUT / "manifest.json", manifest)
    _print_summary(moves, cue_stats)
    return 0


def main() -> None:
    parser = argparse.ArgumentParser(description="Build packages/catalog/v1 artefacts")
    parser.add_argument(
        "--source",
        type=Path,
        default=None,
        help="Local exercises.json (default: fetch pinned dataset)",
    )
    args = parser.parse_args()
    raise SystemExit(asyncio.run(run(args)))


if __name__ == "__main__":
    main()
