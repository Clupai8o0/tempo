"""Draft normalization and scale conversion (from nomnom's meals.test.ts and weight.ts)."""

from __future__ import annotations

from typing import Any

import pytest
from app.schemas.food import MealDraftOut
from app.services import food, food_ai

RAW: dict[str, Any] = {
    "isFood": True,
    "title": " Chicken bowl ",
    "estimateKcal": 720,
    "items": [{"name": "Chicken", "kcal": 200}],
    "questions": [
        {
            "text": "Any extra sauce?",
            "options": [
                {"label": "As pictured", "kcalDelta": 0},
                {"label": "Extra sauce", "kcalDelta": 100},
            ],
        }
    ],
}


def _normalize(**changes: Any) -> MealDraftOut:
    return food.normalize_meal_draft(food_ai.RawMeal.model_validate(RAW | changes))


def _question(*deltas: float) -> dict[str, Any]:
    return {"text": "Portion?", "options": [{"label": "x", "kcalDelta": d} for d in deltas]}


def _total(draft: MealDraftOut, choice: int) -> int:
    return draft.estimate_kcal + sum(q.options[choice].kcal_delta for q in draft.questions)


def test_drops_zero_kcal_and_unnamed_padding_items() -> None:
    draft = _normalize(
        items=[
            {"name": "Toast", "kcal": 200},
            {"name": "Rounding margin", "kcal": 0},
            {"name": " ", "kcal": 40},
        ]
    )
    assert [(i.name, i.kcal) for i in draft.items] == [("Toast", 200)]


def test_rebases_on_the_nearest_option_when_none_is_zero() -> None:
    draft = _normalize(questions=[_question(-30, 80)])
    question = draft.questions[0]
    assert (question.id, question.default_index) == ("q1", 0)
    assert [o.kcal_delta for o in question.options] == [0, 110]
    assert draft.estimate_kcal == 690
    assert (_total(draft, 0), _total(draft, 1)) == (690, 800)


def test_adds_every_question_base_to_the_estimate() -> None:
    draft = _normalize(questions=[_question(-30, 80), _question(40, 120), _question(0, 100)])
    assert draft.estimate_kcal == 730
    assert (_total(draft, 0), _total(draft, 1)) == (730, 1020)


@pytest.mark.parametrize(
    ("estimate", "base", "expected"),
    [(4900, 200, 5000), (10, -100, 0), (6000, -1500, 4500), (-100, 200, 100)],
)
def test_clamps_the_estimate_after_rebasing(estimate: int, base: int, expected: int) -> None:
    draft = _normalize(estimateKcal=estimate, questions=[_question(base, base * 2)])
    assert draft.estimate_kcal == expected


def test_limits_questions_trims_titles_rounds_and_clamps() -> None:
    draft = _normalize(
        title=f" {'x' * 80} ",
        estimateKcal=9000.8,
        questions=[_question(0, 9000, -9000)] * 6,
        items=[{"name": "Rice", "kcal": -5}, {"name": "Cake", "kcal": 9000}],
    )
    assert len(draft.title) == 60
    assert draft.estimate_kcal == 5000
    assert [(i.name, i.kcal) for i in draft.items] == [("Cake", 5000)]
    assert [q.id for q in draft.questions] == ["q1", "q2", "q3"]
    assert [o.kcal_delta for o in draft.questions[0].options] == [0, 2000, -2000]
    assert _normalize(estimateKcal=720.6).estimate_kcal == 721
    assert _normalize(estimateKcal=720.5).estimate_kcal == 721


def test_item_options_and_one_option_questions_are_limited() -> None:
    draft = _normalize(
        title="  ",
        items=[{"name": f"i{n}", "kcal": 10} for n in range(9)],
        questions=[_question(0), _question(0, 1, 2, 3, 4)],
    )
    assert draft.title == "Meal"
    assert len(draft.items) == 6
    assert [(q.id, len(q.options)) for q in draft.questions] == [("q1", 4)]


def test_empties_every_field_when_there_is_no_food() -> None:
    assert _normalize(isFood=False).model_dump() == {
        "is_food": False,
        "title": "",
        "estimate_kcal": 0,
        "items": [],
        "questions": [],
    }


@pytest.mark.parametrize(
    ("value", "unit", "kg"),
    [
        (78.4, "kg", 78.4),
        (172.4, "lb", 78.2),
        (12.5, "st", 79.4),
        (None, "kg", None),
        (78.0, None, None),
        (0, "kg", None),
        (-5, "lb", None),
        (float("inf"), "kg", None),
        (1e308, "kg", None),
        (0.01, "kg", None),
    ],
)
def test_scale_to_kg_keeps_the_shown_reading(
    value: float | None, unit: str | None, kg: float | None
) -> None:
    raw = food_ai.RawScale.model_validate({"value": value, "unit": unit, "shownAs": "shown"})
    reading = food.scale_to_kg(raw)
    assert (reading.kg, reading.shown_as) == (kg, "shown")
