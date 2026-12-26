"""Map normalized dataset records to Tempo catalogue moves (pure functions)."""

from __future__ import annotations

import json
import re
from functools import cache
from pathlib import Path
from typing import Any

CUES_PATH = Path(__file__).with_name("cues.json")
SHORT_NAMES_PATH = Path(__file__).with_name("short_names.json")


@cache
def written_cues() -> dict[str, list[str]]:
    """Hand-written gym cues by slug (tools/cues.json); empty if the file is missing."""
    if not CUES_PATH.exists():
        return {}
    data: dict[str, list[str]] = json.loads(CUES_PATH.read_text(encoding="utf-8"))
    return data


@cache
def short_names() -> dict[str, str]:
    """Hand-written names for a phone row by slug (tools/short_names.json)."""
    data: dict[str, str] = json.loads(SHORT_NAMES_PATH.read_text(encoding="utf-8"))
    return data


MUSCLES = ("Legs", "Back", "Chest", "Shoulders", "Glutes", "Core", "Arms")
EQUIPMENT_ENUM = (
    "Barbell",
    "Dumbbell",
    "Kettlebell",
    "Cable",
    "Machine",
    "Bands",
    "Bodyweight",
    "Other",
)
KINDS = ("strength", "stretch", "plyo", "cardio")
PATTERNS = (
    "squat",
    "lunge",
    "hinge",
    "bridge",
    "push_h",
    "push_v",
    "pull_h",
    "pull_v",
    "curl",
    "extend",
    "raise",
    "fly",
    "leg_iso",
    "calf",
    "core",
    "carry",
    "power",
    "cardio",
    "stretch",
    "other",
)
LOAD_ORDER = ("Knee", "Back", "Shoulder", "Elbow", "Wrist", "Hip", "Ankle", "Neck")
KIT_ORDER = ("Full gym", "Home dumbbells", "Bands", "No equipment", "Seated setup")

MUSCLE_MAP: dict[str, str] = {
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

EQUIPMENT_MAP: dict[str | None, str] = {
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

COMPOUND_PATTERNS = frozenset(
    {
        "squat",
        "lunge",
        "hinge",
        "bridge",
        "push_h",
        "push_v",
        "pull_h",
        "pull_v",
        "power",
        "carry",
    }
)
ISOLATION_PATTERNS = frozenset(
    {"curl", "extend", "raise", "fly", "leg_iso", "calf", "core", "other"}
)

FALLBACK_CUES: dict[str, list[str]] = {
    "squat": ["Sit between your heels", "Knees track over your toes"],
    "lunge": ["Stay tall through the chest", "Front knee stays over the mid-foot"],
    "hinge": ["Push the hips back", "Keep a long spine"],
    "bridge": ["Drive through the heels", "Squeeze at the top"],
    "push_h": ["Brace before you press", "Control the way down"],
    "push_v": ["Ribs down as you press", "Finish with arms by your ears"],
    "pull_h": ["Lead with the elbows", "Squeeze the shoulder blades"],
    "pull_v": ["Pull the elbows to your pockets", "Lower under control"],
    "curl": ["Elbows stay pinned", "Lift without swinging"],
    "extend": ["Keep elbows still", "Straighten without flaring"],
    "raise": ["Lift to shoulder height", "Lower with control"],
    "fly": ["Soft elbows", "Feel the chest stretch"],
    "leg_iso": ["Move only at the knee", "Pause at the squeeze"],
    "calf": ["Rise to the toes", "Lower all the way down"],
    "core": ["Brace like you are about to be poked", "Breathe behind the brace"],
    "carry": ["Stand tall", "Walk with steady steps"],
    "power": ["Explode through the hips", "Land soft and reset"],
    "cardio": ["Find a steady pace", "Keep breathing rhythm"],
    "stretch": ["Ease into the stretch", "Hold without bouncing"],
    "other": ["Move with control", "Stop if anything pinches"],
}

STAPLES: frozenset[str] = frozenset(
    {
        "Barbell Full Squat",
        "Front Barbell Squat",
        "Goblet Squat",
        "Leg Press",
        "Bodyweight Squat",
        "Dumbbell Squat",
        "Hack Squat",
        "Smith Machine Squat",
        "Dumbbell Lunges",
        "Bodyweight Walking Lunge",
        "Split Squat with Dumbbells",
        "Dumbbell Step Ups",
        "Barbell Lunge",
        "Barbell Deadlift",
        "Romanian Deadlift",
        "Stiff-Legged Dumbbell Deadlift",
        "One-Arm Kettlebell Swings",
        "Good Morning",
        "Hyperextensions (Back Extensions)",
        "Barbell Hip Thrust",
        "Barbell Glute Bridge",
        "Single Leg Glute Bridge",
        "Butt Lift (Bridge)",
        "Barbell Bench Press - Medium Grip",
        "Dumbbell Bench Press",
        "Incline Dumbbell Press",
        "Pushups",
        "Incline Push-Up",
        "Dips - Chest Version",
        "Machine Bench Press",
        "Seated Dumbbell Press",
        "Standing Military Press",
        "Arnold Dumbbell Press",
        "Machine Shoulder (Military) Press",
        "Kettlebell Arnold Press",
        "Seated Cable Rows",
        "Bent Over Barbell Row",
        "One-Arm Dumbbell Row",
        "Inverted Row",
        "Bent Over Two-Dumbbell Row",
        "Alternating Kettlebell Row",
        "Pullups",
        "Chin-Up",
        "Wide-Grip Lat Pulldown",
        "Band Assisted Pull-Up",
        "Close-Grip Front Lat Pulldown",
        "Plank",
        "Crunches",
        "Dead Bug",
        "Hanging Leg Raise",
        "Ab Roller",
        "Side Bridge",
        "Russian Twist",
        "Cable Crunch",
        "Mountain Climbers",
        "Dumbbell Bicep Curl",
        "Barbell Curl",
        "Hammer Curls",
        "EZ-Bar Curl",
        "Triceps Pushdown",
        "EZ-Bar Skullcrusher",
        "Bench Dips",
        "Side Lateral Raise",
        "Face Pull",
        "Barbell Shrug",
        "Band Pull Apart",
        "Dumbbell Flyes",
        "Cable Crossover",
        "Butterfly",
        "Leg Extensions",
        "Lying Leg Curls",
        "Seated Leg Curl",
        "Standing Calf Raises",
        "Seated Calf Raise",
        "Calf Raises - With Bands",
        "Farmer's Walk",
        "Band Good Morning",
        "Front Squats With Two Kettlebells",
    }
)

ANDROID_OVERRIDES: dict[str, dict[str, Any]] = {
    "barbell-full-squat": {
        "muscle": "Legs",
        "base_kg": 20,
        "reps": 5,
        "hold": False,
        "cues": [
            "Bar sits on the upper back, not the neck",
            "Brace, then sit between your heels",
            "Knees track over the toes",
            "Drive the floor away to stand",
        ],
    },
    "barbell-deadlift": {
        "muscle": "Back",
        "base_kg": 40,
        "reps": 5,
        "hold": False,
        "cues": [
            "Bar over mid-foot",
            "Pull the slack out before the lift",
            "Push the floor, hips and chest rise together",
            "Lock out tall, no lean back",
        ],
    },
    "pushups": {
        "muscle": "Chest",
        "base_kg": 0,
        "reps": 10,
        "hold": False,
        "cues": [
            "Hands just wider than shoulders",
            "One straight line, head to heel",
            "Chest to a fist from the floor",
            "Spread the floor apart as you press",
        ],
    },
    "one-arm-kettlebell-swings": {
        "muscle": "Glutes",
        "base_kg": 12,
        "reps": 15,
        "hold": False,
        "cues": [
            "Hike the bell back like a football",
            "Snap the hips, arms are just ropes",
            "Float to chest height",
            "Let it fall, then hinge again",
        ],
    },
    "seated-dumbbell-press": {
        "muscle": "Shoulders",
        "base_kg": 8,
        "reps": 8,
        "hold": False,
        "cues": [
            "Sit tall, ribs down",
            "Start at shoulder height, palms forward",
            "Press up and slightly in",
            "Control the way down",
        ],
    },
    "pullups": {
        "muscle": "Back",
        "base_kg": 0,
        "reps": 6,
        "hold": False,
        "cues": [
            "Full hang to start",
            "Pull the elbows down to your pockets",
            "Chin clears the bar",
            "Lower all the way, no kipping",
        ],
    },
    "barbell-bench-press-medium-grip": {
        "muscle": "Chest",
        "base_kg": 20,
        "reps": 5,
        "hold": False,
        "cues": [
            "Eyes under the bar",
            "Shoulder blades pinned back",
            "Touch low on the chest",
            "Press back over the shoulders",
        ],
    },
    "romanian-deadlift": {
        "muscle": "Legs",
        "base_kg": 30,
        "reps": 8,
        "hold": False,
        "cues": [
            "Soft knees",
            "Push the hips back",
            "Bar slides down the thighs",
            "Stop when the hamstrings pull",
        ],
    },
    "seated-cable-rows": {
        "muscle": "Back",
        "base_kg": 20,
        "reps": 10,
        "hold": False,
        "cues": [
            "Sit tall",
            "Lead with the elbows",
            "Squeeze the shoulder blades",
            "Reach long on the return",
        ],
    },
    "plank": {
        "muscle": "Core",
        "base_kg": 0,
        "reps": 45,
        "hold": True,
        "cues": [
            "Elbows under shoulders",
            "Squeeze glutes and quads",
            "Breathe behind the brace",
            "Hold the line",
        ],
    },
    "dumbbell-bicep-curl": {
        "muscle": "Arms",
        "base_kg": 6,
        "reps": 12,
        "hold": False,
        "cues": [
            "Elbows pinned",
            "Turn the pinky up at the top",
            "No swing",
            "Slow on the way down",
        ],
    },
    "barbell-hip-thrust": {
        "muscle": "Glutes",
        "base_kg": 30,
        "reps": 10,
        "hold": False,
        "cues": [
            "Bench under the shoulder blades",
            "Chin tucked",
            "Drive through the heels",
            "Pause at the top",
        ],
    },
}

ANDROID_ID_ORDER: tuple[str, ...] = (
    "squat",
    "deadlift",
    "pushup",
    "swing",
    "press",
    "pullup",
    "bench",
    "rdl",
    "row",
    "plank",
    "curl",
    "hipthrust",
)

ANDROID_ID_TO_SLUG: dict[str, str] = {
    "squat": "barbell-full-squat",
    "deadlift": "barbell-deadlift",
    "pushup": "pushups",
    "swing": "one-arm-kettlebell-swings",
    "press": "seated-dumbbell-press",
    "pullup": "pullups",
    "bench": "barbell-bench-press-medium-grip",
    "rdl": "romanian-deadlift",
    "row": "seated-cable-rows",
    "plank": "plank",
    "curl": "dumbbell-bicep-curl",
    "hipthrust": "barbell-hip-thrust",
}

CUE_SKIP = (
    "starting position",
    "repeat",
    "recommended",
    "desired amount",
    "number of repetitions",
)


def _record_fields(rec: Any) -> dict[str, Any]:
    if hasattr(rec, "model_dump"):
        data = rec.model_dump()
        return {
            "slug": data["slug"],
            "name": data["name"],
            "source_id": data["source_id"],
            "category": data.get("category"),
            "force": data.get("force"),
            "level": data.get("level"),
            "mechanic": data.get("mechanic"),
            "equipment": data.get("equipment"),
            "primary": data.get("primary_muscles") or [],
            "secondary": data.get("secondary_muscles") or [],
            "instructions": data.get("instructions") or [],
        }
    if isinstance(rec, dict):
        return {
            "slug": rec["slug"],
            "name": rec["name"],
            "source_id": rec["source_id"],
            "category": rec.get("category"),
            "force": rec.get("force"),
            "level": rec.get("level"),
            "mechanic": rec.get("mechanic"),
            "equipment": rec.get("equipment"),
            "primary": rec.get("primary") or rec.get("primary_muscles") or [],
            "secondary": rec.get("secondary") or rec.get("secondary_muscles") or [],
            "instructions": rec.get("instructions") or [],
        }
    raise TypeError(f"unsupported record type: {type(rec)!r}")


def map_muscle(primary: list[str]) -> str:
    if not primary:
        return "Core"
    return MUSCLE_MAP.get(primary[0], "Core")


def map_equipment(equipment: str | None) -> str:
    key = equipment.lower() if equipment else None
    return EQUIPMENT_MAP.get(key, EQUIPMENT_MAP.get(equipment, "Other"))


def map_kind(category: str | None, force: str | None = None) -> str:
    if not category:
        return "strength"
    cat = category.lower()
    if cat == "stretching":
        return "stretch"
    if cat == "plyometrics":
        return "strength" if force == "static" else "plyo"
    if cat == "cardio":
        return "cardio"
    return "strength"


def _name_lower(name: str) -> str:
    return name.lower()


def _has(n: str, terms: tuple[str, ...]) -> bool:
    """True when a term starts a word in ``n`` ("row" matches "rows", not "prowler")."""
    return any(re.search(r"(?<![a-z0-9])" + re.escape(t), n) for t in terms)


def map_pattern(
    *,
    name: str,
    category: str | None,
    kind: str,
    primary: list[str],
    mechanic: str | None,
) -> str:
    n = _name_lower(name)
    cat = (category or "").lower()
    p0 = primary[0] if primary else ""

    if kind == "stretch":
        return "stretch"
    if kind == "cardio":
        return "cardio"
    if cat == "olympic weightlifting" or _has(n, ("clean", "snatch", "jerk")):
        return "power"
    if kind == "plyo":
        if _has(n, ("push-up",)) or _has(n, ("pushup",)):
            return "push_h"
        return "power"
    if _has(n, ("farmer", "carry", "yoke")):
        return "carry"
    if p0 == "calves":
        return "calf"
    if p0 == "abdominals":
        return "core"
    if _has(n, ("hip thrust", "glute bridge", "butt lift")) or (
        _has(n, ("bridge",)) and p0 in ("glutes", "hamstrings")
    ):
        return "bridge"
    if _has(n, ("lunge", "split squat", "step-up", "step up")):
        return "lunge"
    if _has(n, ("squat", "leg press", "hack")):
        return "squat"
    hinge_terms = (
        "deadlift",
        "good morning",
        "swing",
        "hyperextension",
        "back extension",
        "pull through",
        "glute ham",
        "rdl",
    )
    if _has(n, hinge_terms):
        return "hinge"
    leg_iso_primaries = ("quadriceps", "hamstrings", "adductors", "abductors", "glutes")
    if _has(n, ("leg extension", "leg curl", "adduct", "abduct")) or (
        p0 in leg_iso_primaries and mechanic == "isolation"
    ):
        return "leg_iso"
    if p0 in leg_iso_primaries:
        return "squat"
    if p0 in ("biceps", "forearms"):
        return "curl"
    if p0 == "triceps":
        if mechanic == "compound" and _has(n, ("press", "dip", "push")):
            return "push_h"
        return "extend"
    if p0 == "chest":
        fly_terms = (
            "fly",
            "flye",
            "crossover",
            "cross over",
            "pec deck",
            "butterfly",
            "squeeze",
        )
        if _has(n, fly_terms):
            return "fly"
        return "push_h"
    if p0 == "shoulders":
        if _has(n, ("press", "handstand", "push")):
            return "push_v"
        return "raise"
    if p0 == "lats":
        if _has(n, ("row",)):
            return "pull_h"
        return "pull_v"
    if p0 in ("middle back", "traps"):
        if _has(n, ("shrug", "upright")):
            return "raise"
        return "pull_h"
    if p0 == "lower back":
        return "hinge"
    return "other"


def compute_hold(*, kind: str, pattern: str, force: str | None, name: str) -> bool:
    n = _name_lower(name)
    if kind in ("stretch", "cardio"):
        return True
    if pattern == "carry":
        return True
    if force == "static":
        return True
    if _has(n, ("push-up", "push up", "pushup")):
        return False
    hold_terms = ("plank", "wall sit", "isometric", "l-sit", "hollow hold", "dead hang")
    return _has(n, hold_terms)


# First weights are for someone new to the move (D48): the empty bar unless the bar starts on the
# floor or the hips do the work. Going up is one flick, a first set that is too heavy is not.
def _barbell_base(name: str, pattern: str) -> float:
    n = _name_lower(name)
    if _has(n, ("deadlift",)) and pattern == "hinge" and not _has(n, ("one-arm",)):
        return 40.0
    if pattern in ("bridge", "pull_h"):
        return 30.0
    return 20.0


def _barbell_reps(pattern: str) -> int:
    if pattern == "power":
        return 3
    if pattern in ("squat", "hinge", "push_h", "push_v", "pull_h"):
        return 5
    if pattern in ISOLATION_PATTERNS:
        return 12
    return 8


def _dumbbell_base(pattern: str) -> float:
    if pattern in COMPOUND_PATTERNS:
        return 8.0
    return 4.0


def _dumbbell_reps(pattern: str) -> int:
    if pattern in COMPOUND_PATTERNS:
        return 8
    if pattern == "calf":
        return 15
    if pattern in ISOLATION_PATTERNS:
        return 12
    return 8


def _kettlebell_base(pattern: str) -> float:
    return 12.0 if pattern == "hinge" else 8.0


def _kettlebell_reps(pattern: str) -> int:
    if pattern == "hinge":
        return 15
    if pattern == "power":
        return 5
    return 8


def _cable_base(pattern: str) -> float:
    return 20.0 if pattern in COMPOUND_PATTERNS else 10.0


def _cable_reps(pattern: str) -> int:
    return 10 if pattern in COMPOUND_PATTERNS else 12


def _machine_base(name: str, pattern: str) -> float:
    if pattern == "squat" and _has(_name_lower(name), ("leg press", "hack squat")):
        return 40.0
    if pattern in COMPOUND_PATTERNS:
        return 20.0
    return 10.0


def _machine_reps(pattern: str) -> int:
    return 10 if pattern in COMPOUND_PATTERNS else 12


def _other_base(name: str, equipment: str | None) -> float:
    n = _name_lower(name)
    eq = (equipment or "").lower()
    if _has(n, ("medicine ball",)) or eq == "medicine ball":
        return 4.0
    if _has(n, ("plate", "svend", "crucifix")):
        return 5.0
    if _has(n, ("deadlift",)):
        return 40.0
    if _has(n, ("sled", "prowler", "sandbag", "circus bell", "drag", "chain")):
        return 20.0
    if _has(
        n,
        (
            "stone",
            "log",
            "tire",
            "keg",
            "axle",
            "trap bar",
            "rickshaw",
            "power stairs",
        ),
    ):
        return 20.0
    return 0.0


def compute_base_reps(
    *,
    name: str,
    equipment: str,
    raw_equipment: str | None = None,
    kind: str,
    pattern: str,
    hold: bool,
) -> tuple[float, int]:
    if kind == "plyo" and equipment not in ("Barbell", "Dumbbell", "Kettlebell"):
        return 0.0, 8

    if hold and pattern != "carry":
        if kind == "stretch":
            return 0.0, 30
        if kind == "cardio":
            return 0.0, 300
        held = _other_base(name, raw_equipment) if equipment == "Other" else 0.0
        return held, 45 if pattern == "core" else 30

    if pattern == "carry":
        if equipment in ("Dumbbell", "Kettlebell"):
            base = 12.0
        elif equipment in ("Barbell", "Other"):
            base = 20.0
        else:
            base = 0.0
        return base, 40

    if equipment in ("Bodyweight", "Bands"):
        reps = (
            6
            if pattern == "pull_v"
            else (
                15
                if pattern == "core"
                else 15 if pattern == "calf" else 8 if kind == "plyo" else 10
            )
        )
        return 0.0, reps

    if equipment == "Barbell":
        return _barbell_base(name, pattern), _barbell_reps(pattern)
    if equipment == "Dumbbell":
        return _dumbbell_base(pattern), _dumbbell_reps(pattern)
    if equipment == "Kettlebell":
        return _kettlebell_base(pattern), _kettlebell_reps(pattern)
    if equipment == "Cable":
        return _cable_base(pattern), _cable_reps(pattern)
    if equipment == "Machine":
        return _machine_base(name, pattern), _machine_reps(pattern)

    base = _other_base(name, raw_equipment)
    reps = 10 if base == 0 else 8
    return base, reps


def trim_cue_sentence(sentence: str) -> tuple[str, bool]:
    """Return trimmed cue and whether it was truncated past 120 chars."""
    s = sentence.replace("\u2014", ", ").strip()
    if s.endswith("."):
        s = s[:-1].rstrip()
    if len(s) <= 120:
        return s, False
    cut = s[:120]
    for sep in (",", ";"):
        idx = cut.rfind(sep)
        if idx >= 30:
            return cut[:idx].rstrip(), True
    space = cut[:117].rfind(" ")
    if space >= 30:
        return cut[:space].rstrip() + "...", True
    return cut[:117].rstrip() + "...", True


def extract_cues(
    instructions: list[str],
    pattern: str,
    *,
    overrides: dict[str, Any] | None = None,
    written: list[str] | None = None,
) -> tuple[list[str], int, bool]:
    if overrides and "cues" in overrides:
        clean = [c.replace("\u2014", ", ") for c in overrides["cues"]]
        return clean, 0, False
    if written:
        return list(written), 0, False

    cues: list[str] = []
    cut_count = 0
    seen: set[str] = set()
    for step in instructions:
        if not step:
            continue
        first = step.split(".")[0].strip()
        if len(first) < 12:
            continue
        low = first.lower()
        if any(skip in low for skip in CUE_SKIP):
            continue
        cue, was_cut = trim_cue_sentence(first)
        if len(cue) < 12:
            continue
        key = cue.lower()
        if key in seen:
            continue
        seen.add(key)
        cues.append(cue)
        if was_cut:
            cut_count += 1
        if len(cues) >= 4:
            break

    used_fallback = False
    fallbacks = FALLBACK_CUES.get(pattern, FALLBACK_CUES["other"])
    fi = 0
    while len(cues) < 2 and fi < len(fallbacks):
        fb = fallbacks[fi]
        fi += 1
        if fb.lower() not in seen:
            cues.append(fb)
            seen.add(fb.lower())
            used_fallback = True
    return cues[:4], cut_count, used_fallback


def compute_loads(
    *,
    pattern: str,
    kind: str,
    equipment: str,
    name: str,
    primary: list[str],
) -> list[str]:
    n = _name_lower(name)
    loads: list[str] = []
    if pattern == "squat":
        loads = ["Knee", "Hip", "Ankle"]
        if equipment == "Barbell":
            loads.append("Back")
    elif pattern == "lunge":
        loads = ["Knee", "Hip", "Ankle"]
    elif pattern == "hinge":
        loads = ["Back", "Hip", "Knee"]
    elif pattern == "bridge":
        loads = ["Hip", "Knee"]
    elif pattern == "push_h":
        loads = ["Shoulder", "Elbow", "Wrist"]
    elif pattern == "push_v":
        loads = ["Shoulder", "Elbow", "Wrist", "Neck"]
    elif pattern == "pull_h":
        loads = ["Back", "Shoulder", "Elbow"]
    elif pattern == "pull_v":
        loads = ["Shoulder", "Elbow"]
    elif pattern == "carry":
        loads = ["Back", "Wrist", "Hip"]
    elif pattern == "core":
        loads = ["Back"]
        if _has(
            n,
            (
                "plank",
                "side bridge",
                "mountain climber",
                "ab roller",
                "push",
                "bear crawl",
                "spider",
            ),
        ):
            loads.extend(["Shoulder", "Wrist"])
    elif pattern in ("curl", "extend"):
        loads = ["Elbow", "Wrist"]
    elif pattern == "raise":
        loads = ["Shoulder"]
        if _has(n, ("shrug",)):
            loads.append("Neck")
    elif pattern == "fly":
        loads = ["Shoulder", "Elbow"]
    elif pattern == "leg_iso":
        loads = ["Hip" if _has(n, ("adduct", "abduct")) else "Knee"]
    elif pattern == "calf":
        loads = ["Ankle"]
    elif pattern == "power":
        loads = ["Knee", "Hip", "Ankle"]
        if kind != "plyo":
            loads.extend(["Back", "Shoulder", "Wrist"])
    elif pattern == "cardio":
        loads = ["Knee", "Ankle"]
        if _has(n, ("row",)):
            loads.extend(["Back", "Knee"])
    elif pattern in ("stretch", "other"):
        loads = []

    if primary and primary[0] == "neck" and "Neck" not in loads:
        loads.append("Neck")
    if _has(n, ("overhead", "get-up", "windmill", "snatch", "jerk")):
        loads.extend(x for x in ("Shoulder", "Wrist") if x not in loads)

    ordered = [x for x in LOAD_ORDER if x in loads]
    return ordered


def compute_seated(
    *,
    name: str,
    kind: str,
    hold: bool,
    pattern: str,
    equipment: str,
    slug: str,
) -> bool:
    if slug in (
        "seated-dumbbell-press",
        "seated-cable-rows",
        "dumbbell-bicep-curl",
    ):
        return True
    if kind != "strength" or hold:
        return False
    n = _name_lower(name)
    if _has(n, ("seated", "sitting", "preacher")):
        return True
    if equipment == "Machine" and _has(n, ("chest press", "shoulder press")):
        return True
    if pattern not in ("curl", "extend", "raise", "fly", "push_v"):
        return False
    if equipment not in ("Dumbbell", "Cable", "Bands"):
        return False
    bad = (
        "standing",
        "lying",
        "bent",
        "prone",
        "supine",
        "kneeling",
        "incline",
        "decline",
        "ball",
        "squat",
        "lunge",
        "floor",
        "flat",
        "bench",
        "skull",
        "kickback",
        "tate",
        "fly",
        "flye",
        "flyes",
    )
    return not _has(n, bad)


def _no_equipment_ok(name: str, equipment: str) -> bool:
    if equipment != "Bodyweight":
        return False
    n = _name_lower(name)
    blocked = (
        "pull-up",
        "pullup",
        "chin-up",
        "chin up",
        "chinup",
        "dip",
        "bar",
        "bench",
        "box",
        "ring",
        "hanging",
        "step",
        "inverted",
        "rack",
        "rope",
        "suspension",
        "glute ham",
        "glute-ham",
        "sled",
        "dumbbell",
        "ball",
        "decline crunch",
        "decline oblique",
        "decline reverse",
        "gorilla",
        "wind sprint",
        "body tricep press",
        "manual",
        "towel",
        "partner",
    )
    return not _has(n, blocked)


def compute_kit(*, equipment: str, seated: bool, name: str) -> list[str]:
    kits: set[str] = {"Full gym"}
    no_eq = _no_equipment_ok(name, equipment)
    if no_eq:
        kits.add("No equipment")
    if no_eq or equipment == "Dumbbell":
        kits.add("Home dumbbells")
    if no_eq or equipment == "Bands":
        kits.add("Bands")
    if seated:
        kits.add("Seated setup")
    return [k for k in KIT_ORDER if k in kits]


def to_move(rec: Any, overrides: dict[str, dict[str, Any]] | None = None) -> dict[str, Any]:
    """Map one normalized record to a catalogue move (README field order)."""
    fields = _record_fields(rec)
    slug = fields["slug"]
    name = fields["name"]
    primary = fields["primary"]
    secondary = fields["secondary"]
    level = fields["level"] or "beginner"
    equipment = map_equipment(fields["equipment"])
    kind = map_kind(fields["category"], fields["force"])
    muscle = map_muscle(primary)
    pattern = map_pattern(
        name=name,
        category=fields["category"],
        kind=kind,
        primary=primary,
        mechanic=fields["mechanic"],
    )
    hold = compute_hold(kind=kind, pattern=pattern, force=fields["force"], name=name)
    base_kg, reps = compute_base_reps(
        name=name,
        equipment=equipment,
        raw_equipment=fields["equipment"],
        kind=kind,
        pattern=pattern,
        hold=hold,
    )
    assisted = equipment == "Machine" and "assisted" in _name_lower(name)
    ov = (overrides or {}).get(slug) or ANDROID_OVERRIDES.get(slug)
    cues, _, _ = extract_cues(
        fields["instructions"], pattern, overrides=ov, written=written_cues().get(slug)
    )
    if ov:
        muscle = ov["muscle"]
        base_kg = float(ov["base_kg"])
        reps = int(ov["reps"])
        hold = bool(ov["hold"])
        cues = list(ov["cues"])
    loads = compute_loads(
        pattern=pattern, kind=kind, equipment=equipment, name=name, primary=primary
    )
    seated = compute_seated(
        name=name,
        kind=kind,
        hold=hold,
        pattern=pattern,
        equipment=equipment,
        slug=slug,
    )
    kit = compute_kit(equipment=equipment, seated=seated, name=name)
    staple = name in STAPLES or slug in ANDROID_OVERRIDES

    return {
        "slug": slug,
        "name": name,
        "short": short_names().get(slug),
        "source_id": fields["source_id"],
        "muscle": muscle,
        "primary": primary,
        "secondary": secondary,
        "equipment": equipment,
        "kind": kind,
        "pattern": pattern,
        "level": level,
        "mechanic": fields["mechanic"],
        "force": fields["force"],
        "hold": hold,
        "reps": reps,
        "base_kg": base_kg,
        "assisted": assisted,
        "cues": cues,
        "loads": loads,
        "seated": seated,
        "kit": kit,
        "staple": staple,
    }


def build_moves(
    records: list[Any],
    overrides: dict[str, dict[str, Any]] | None = None,
) -> tuple[list[dict[str, Any]], dict[str, int]]:
    """Build all moves and return aggregate cue stats."""
    stats = {"cues_cut": 0, "fallback_cues": 0}
    moves: list[dict[str, Any]] = []
    for rec in records:
        fields = _record_fields(rec)
        slug = fields["slug"]
        pattern = map_pattern(
            name=fields["name"],
            category=fields["category"],
            kind=map_kind(fields["category"], fields["force"]),
            primary=fields["primary"],
            mechanic=fields["mechanic"],
        )
        ov = (overrides or {}).get(slug) or ANDROID_OVERRIDES.get(slug)
        _, cut, fb = extract_cues(
            fields["instructions"], pattern, overrides=ov, written=written_cues().get(slug)
        )
        stats["cues_cut"] += cut
        if fb:
            stats["fallback_cues"] += 1
        moves.append(to_move(rec, overrides))
    moves.sort(key=lambda m: m["slug"])
    return moves, stats


def verify_staples_and_android(records: list[Any]) -> None:
    names = {_record_fields(r)["name"] for r in records}
    missing = sorted(STAPLES - names)
    if missing:
        raise RuntimeError(f"missing STAPLES names: {missing[:5]} ... ({len(missing)} total)")
    slugs = {_record_fields(r)["slug"] for r in records}
    for slug in ANDROID_OVERRIDES:
        if slug not in slugs:
            raise RuntimeError(f"android override slug missing after parse: {slug}")
