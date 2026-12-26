"""Request and response shapes for food reads (docs/23).

Sizes and pairings are checked in ``services/photo_ai``, so a rejected photo is never echoed back in
a validation error.
"""

from __future__ import annotations

from pydantic import BaseModel, ConfigDict


class ReadScaleRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    image_base64: str | None = None
    media_type: str | None = None


class ReadMealRequest(ReadScaleRequest):
    note: str | None = None


class MealItemOut(BaseModel):
    name: str
    kcal: int


class MealOptionOut(BaseModel):
    label: str
    kcal_delta: int


class MealQuestionOut(BaseModel):
    id: str
    text: str
    options: list[MealOptionOut]
    default_index: int


class MealDraftOut(BaseModel):
    is_food: bool
    title: str
    estimate_kcal: int
    items: list[MealItemOut]
    questions: list[MealQuestionOut]


class WeightReadingOut(BaseModel):
    kg: float | None
    shown_as: str | None
