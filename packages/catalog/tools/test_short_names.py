"""Pytest checks for exercise short display names."""

from __future__ import annotations

import json
import re
from pathlib import Path

import pytest

_TOOLS = Path(__file__).resolve().parent
_MOVES_PATH = _TOOLS.parent / "v1" / "moves.json"
_SHORT_NAMES_PATH = _TOOLS / "short_names.json"

MAX_LEN = 26
ALLOWED_CHARS_RE = re.compile(r"^[A-Za-z0-9 \-/\'°.]+$")
BRACKETS = ("(", ")", "[", "]", "{", "}")
ALLOWED_UPPER = {"EZ"}
BANNED_ABBREVS = {
    "RDL",
    "DB",
    "BB",
    "KB",
    "DL",
    "ROM",
    "EXT",
    "ALT",
    "OHP",
    "BTN",
    "CGBP",
    "TGU",
    "MED",
    "INC",
    "DEC",
    "REV",
    "SHLDR",
    "POS",
    "TECH",
    "EX",
}


def _needs_short_name(name: str) -> bool:
    if len(name) > MAX_LEN:
        return True
    if " - " in name:
        return True
    return any(ch in name for ch in BRACKETS)


def _norm(name: str) -> str:
    return re.sub(r"[\s-]+", "", name).lower()


@pytest.fixture(scope="module")
def moves() -> dict[str, dict]:
    doc = json.loads(_MOVES_PATH.read_text(encoding="utf-8"))
    return {m["slug"]: m for m in doc["moves"]}


@pytest.fixture(scope="module")
def short_names_text() -> str:
    return _SHORT_NAMES_PATH.read_text(encoding="utf-8")


@pytest.fixture(scope="module")
def short_names(short_names_text: str) -> dict[str, str]:
    data = json.loads(short_names_text)
    assert isinstance(data, dict)
    return data


def test_json_formatting(short_names_text: str, short_names: dict[str, str]) -> None:
    assert "\u2014" not in short_names_text
    assert "\u2013" not in short_names_text
    keys = list(short_names.keys())
    assert keys == sorted(keys), "short_names.json must be sorted by slug"
    expected = json.dumps(short_names, indent=1, sort_keys=True, ensure_ascii=False) + "\n"
    assert short_names_text == expected, "short_names.json must use 1-space indent"


def test_rule_1_coverage_and_max_length(
    moves: dict[str, dict], short_names: dict[str, str]
) -> None:
    expected_slugs = {
        slug for slug, move in moves.items() if _needs_short_name(move["name"])
    }
    actual_slugs = set(short_names.keys())
    missing = sorted(expected_slugs - actual_slugs)
    extra = sorted(actual_slugs - expected_slugs)
    assert not missing, f"Missing short names for: {missing}"
    assert not extra, f"Unexpected short names for <=26 plain names: {extra}"

    too_long = [
        (slug, val, len(val))
        for slug, val in short_names.items()
        if not isinstance(val, str) or len(val) == 0 or len(val) > MAX_LEN
    ]
    assert not too_long, f"Invalid or too-long short names: {too_long}"


def test_rule_2_unique_shown_names(
    moves: dict[str, dict], short_names: dict[str, str]
) -> None:
    seen: dict[str, list[tuple[str, str]]] = {}
    for slug, move in moves.items():
        shown = short_names.get(slug, move["name"])
        key = _norm(shown)
        seen.setdefault(key, []).append((slug, shown))
    collisions = {k: v for k, v in seen.items() if len(v) > 1}
    assert not collisions, f"Colliding shown names: {collisions}"
    assert sum(len(v) for v in seen.values()) == 873


def test_rule_3_valid_slugs_and_shorter(
    moves: dict[str, dict], short_names: dict[str, str]
) -> None:
    unknown = sorted(set(short_names) - set(moves))
    assert not unknown, f"Unknown slugs: {unknown}"

    unchanged = [
        slug for slug, val in short_names.items() if val == moves[slug]["name"]
    ]
    assert not unchanged, f"Short name equal to original: {unchanged}"

    longer = [
        (slug, moves[slug]["name"], val)
        for slug, val in short_names.items()
        if len(val) > len(moves[slug]["name"])
    ]
    assert not longer, f"Short name longer than original: {longer}"


def test_rule_4_characters_and_title_case(short_names: dict[str, str]) -> None:
    bad_chars = []
    bad_spacing = []
    bad_case = []

    for slug, val in short_names.items():
        if not ALLOWED_CHARS_RE.match(val):
            bad_chars.append((slug, val))
        if any(ch in val for ch in BRACKETS) or " - " in val:
            bad_chars.append((slug, val))
        if val != val.strip() or "  " in val or " -" in val or "- " in val:
            bad_spacing.append((slug, val))

        tokens = re.split(r"[\s/\-]+", val)
        for tok in tokens:
            if not tok:
                bad_spacing.append((slug, val))
                continue
            alpha = re.sub(r"[^A-Za-z']", "", tok)
            if not alpha:
                continue
            if alpha[0].islower():
                bad_case.append((slug, val, tok))
            elif len(alpha) >= 2 and alpha.isupper() and alpha not in ALLOWED_UPPER:
                bad_case.append((slug, val, tok))

    assert not bad_chars, f"Disallowed characters: {bad_chars}"
    assert not bad_spacing, f"Bad spacing/hyphens: {bad_spacing}"
    assert not bad_case, f"Title Case violations: {bad_case}"


def test_rule_5_no_disallowed_abbreviations(short_names: dict[str, str]) -> None:
    violations = []
    for slug, val in short_names.items():
        if "." in val:
            # Allow decimal numbers like 1.5, disallow abbreviated words like Ext.
            if re.search(r"[A-Za-z]\.", val):
                violations.append((slug, val, "period-abbreviation"))
        for tok in re.split(r"[\s/\-]+", val):
            clean = re.sub(r"[^A-Za-z]", "", tok)
            if not clean:
                continue
            upper = clean.upper()
            if upper in BANNED_ABBREVS:
                violations.append((slug, val, tok))
            elif len(clean) >= 2 and clean.isupper() and clean not in ALLOWED_UPPER:
                violations.append((slug, val, tok))
    assert not violations, f"Disallowed abbreviations: {violations}"
