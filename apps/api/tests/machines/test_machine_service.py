"""Pure normalization: no inference, conversion, network or database."""

from __future__ import annotations

from typing import Any

import pytest
from app.schemas.machines import MachineReadingOut
from app.services.machines import RawMachine, normalize_machine

from tests.machines.conftest import STACK


def _normalize(**changes: Any) -> MachineReadingOut:
    return normalize_machine(RawMachine.model_validate(STACK | changes))


@pytest.mark.parametrize("kind", ["stack", "dumbbells"])
@pytest.mark.parametrize("unit", ["kg", "lb", None])
def test_keeps_printed_weights_and_unit(kind: str, unit: str | None) -> None:
    assert _normalize(kind=kind, unit=unit).model_dump() == STACK | {"kind": kind, "unit": unit}


@pytest.mark.parametrize("kind", ["unmarked", "plates", "none"])
def test_other_kinds_discard_every_reading(kind: str) -> None:
    assert _normalize(kind=kind).model_dump() == {
        "kind": kind,
        "unit": None,
        "weights": [],
        "add_on": None,
        "sure": False,
    }


def test_filters_rounds_sorts_and_deduplicates() -> None:
    reading = _normalize(
        weights=[
            30,
            float("nan"),
            10.004,
            10.003,
            20.126,
            float("inf"),
            -float("inf"),
            -2,
            0,
            0.001,
            500,
            500.001,
            1e308,
        ],
    )
    assert reading.weights == [10, 20.13, 30, 500]
    assert reading.unit == "kg"


def test_lb_limit_is_judged_in_kg_without_converting_the_output() -> None:
    assert _normalize(unit="lb", weights=[100, 500, 1000, 1102.31, 1102.32]).weights == [
        100,
        500,
        1000,
        1102.31,
    ]


def test_limits_to_80_sorted_unique_settings() -> None:
    raw = list(range(100, 0, -1)) * 2
    assert _normalize(weights=raw).weights == list(range(1, 81))


@pytest.mark.parametrize("kind", ["stack", "dumbbells"])
@pytest.mark.parametrize("weights", [[], [10], [10, 10.001], [0, -1, float("nan")]])
def test_fewer_than_two_settings_becomes_none(kind: str, weights: list[float]) -> None:
    assert _normalize(kind=kind, weights=weights).model_dump() == {
        "kind": "none",
        "unit": None,
        "weights": [],
        "add_on": None,
        "sure": False,
    }


@pytest.mark.parametrize(
    ("add_on", "expected"),
    [
        (None, None),
        (2.5, 2.5),
        (0.125, 0.125),
        (0, None),
        (-1, None),
        (10, None),
        (11, None),
        (float("nan"), None),
        (float("inf"), None),
        (0.001, None),
        (9.999, None),
    ],
)
def test_add_on_is_positive_finite_and_smaller_than_the_gap(
    add_on: float | None, expected: float | None
) -> None:
    assert _normalize(add_on=add_on).add_on == expected


def test_uses_the_largest_gap_after_normalizing() -> None:
    assert _normalize(weights=[10, 15, 30], add_on=10).add_on == 10
    assert _normalize(weights=[1.1, 1.2], add_on=0.1).add_on is None


def test_keeps_an_uncertain_reading_uncertain_and_does_not_fill_a_gap() -> None:
    assert _normalize(weights=[10, 30], sure=False).model_dump() == {
        "kind": "stack",
        "unit": "kg",
        "weights": [10, 30],
        "add_on": 2.5,
        "sure": False,
    }
