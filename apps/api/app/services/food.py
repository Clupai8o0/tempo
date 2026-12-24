"""Food reads (docs/23 F2): validate the input, count it, ask the model, tidy the answer.

Nothing about the food is stored. The only write is the ``ai_calls`` row in
:mod:`app.services.ai_usage`.
"""

from __future__ import annotations

import base64
import binascii
import math
import uuid

from sqlalchemy.ext.asyncio import AsyncSession

from app.core import errors
from app.schemas.food import (
    MealDraftOut,
    MealItemOut,
    MealOptionOut,
    MealQuestionOut,
    WeightReadingOut,
)
from app.services import ai_usage, food_ai

MEDIA_TYPES = ("image/jpeg", "image/png", "image/webp")
MAX_IMAGE_BYTES = 3 * 1024 * 1024
_MAX_BASE64_CHARS = 4 * math.ceil(MAX_IMAGE_BYTES / 3)
_MIN_BASE64_CHARS = 100
MAX_NOTE_CHARS = 500
_KG_PER_UNIT = {"kg": 1.0, "lb": 0.45359237, "st": 6.35029318}


def _round_half_up(value: float) -> int:
    return math.floor(value + 0.5)


def _integer(value: float, low: int, high: int) -> int:
    return max(low, min(high, _round_half_up(value if math.isfinite(value) else 0)))


def normalize_meal_draft(raw: food_ai.RawMeal) -> MealDraftOut:
    """Clamp the model's numbers and make "no change" exactly one zero-delta option."""
    if not raw.is_food:
        return MealDraftOut(is_food=False, title="", estimate_kcal=0, items=[], questions=[])

    estimate = raw.estimate_kcal
    questions: list[MealQuestionOut] = []
    for question in [q for q in raw.questions if len(q.options) >= 2][:3]:
        options = [
            MealOptionOut(label=o.label.strip(), kcal_delta=_integer(o.kcal_delta, -2000, 2000))
            for o in question.options[:4]
        ]
        deltas = [o.kcal_delta for o in options]
        if 0 in deltas:
            default = deltas.index(0)
        else:
            # Re-base on the option nearest zero, moving its calories into the estimate.
            default = min(range(len(deltas)), key=lambda i: abs(deltas[i]))
            base = deltas[default]
            estimate += base
            for option in options:
                option.kcal_delta = _integer(option.kcal_delta - base, -2000, 2000)
        questions.append(
            MealQuestionOut(
                id=f"q{len(questions) + 1}",
                text=question.text.strip(),
                options=options,
                default_index=default,
            )
        )

    items = [
        MealItemOut(name=i.name.strip(), kcal=_integer(i.kcal, 0, 5000)) for i in raw.items[:6]
    ]
    return MealDraftOut(
        is_food=True,
        title=raw.title.strip()[:60] or "Meal",
        estimate_kcal=_integer(estimate, 0, 5000),
        # A zero-kcal "item" is the model padding the list, never food worth showing.
        items=[i for i in items if i.kcal > 0 and i.name],
        questions=questions,
    )


def scale_to_kg(reading: food_ai.RawScale) -> WeightReadingOut:
    value, unit = reading.value, reading.unit
    # Scaling can overflow a finite number, so the check comes after it.
    tenths = value * _KG_PER_UNIT[unit] * 10 if value is not None and unit is not None else 0.0
    if not math.isfinite(tenths) or tenths <= 0:
        return WeightReadingOut(kg=None, shown_as=reading.shown_as)
    kg = _round_half_up(tenths) / 10
    return WeightReadingOut(kg=kg if kg > 0 else None, shown_as=reading.shown_as)


def _photo(image_base64: str | None, media_type: str | None) -> food_ai.Photo | None:
    if image_base64 is None and media_type is None:
        return None
    if image_base64 is None or media_type is None:
        raise errors.validation("Send image_base64 and media_type together.")
    if media_type not in MEDIA_TYPES:
        raise errors.validation("The photo must be a JPEG, PNG or WebP.")
    if len(image_base64) > _MAX_BASE64_CHARS:
        raise errors.validation("The photo must be 3 MB or smaller.")
    try:
        decoded = base64.b64decode(image_base64, validate=True)
    except (binascii.Error, ValueError):
        raise errors.validation("image_base64 is not valid base64.") from None
    if len(decoded) > MAX_IMAGE_BYTES:
        raise errors.validation("The photo must be 3 MB or smaller.")
    if len(image_base64) < _MIN_BASE64_CHARS:
        raise errors.validation("That photo is empty or cut off.")
    return food_ai.Photo(data=image_base64, media_type=media_type)


async def read_meal(
    db: AsyncSession,
    *,
    user_id: uuid.UUID,
    image_base64: str | None = None,
    media_type: str | None = None,
    note: str | None = None,
) -> MealDraftOut:
    """A meal draft from a photo, a photo with a note, or a note alone."""
    photo = _photo(image_base64, media_type)
    if note is not None:
        note = note.strip()
        if not 1 <= len(note) <= MAX_NOTE_CHARS:
            raise errors.validation(f"A note must be 1 to {MAX_NOTE_CHARS} characters.")
    if photo is None and note is None:
        raise errors.validation("Provide a photo or a meal note.")
    food_ai.api_key()  # no key is a 503 that costs the caller nothing
    await ai_usage.reserve(db, user_id=user_id, kind="meal_photo" if photo else "meal_text")
    return normalize_meal_draft(await food_ai.estimate_meal(photo=photo, note=note))


async def read_scale(
    db: AsyncSession,
    *,
    user_id: uuid.UUID,
    image_base64: str | None,
    media_type: str | None,
) -> WeightReadingOut:
    """The weight on a scale's display, in kg. ``kg`` is null when it can't be read."""
    photo = _photo(image_base64, media_type)
    if photo is None:
        raise errors.validation("Provide a photo of the scale.")
    food_ai.api_key()
    await ai_usage.reserve(db, user_id=user_id, kind="scale")
    return scale_to_kg(await food_ai.read_scale(photo))
