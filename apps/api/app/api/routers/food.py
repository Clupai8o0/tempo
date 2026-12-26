"""Food reads: a meal from a photo or note, a weight from a scale photo (docs/23)."""

from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import CurrentUser, current_user, get_db
from app.schemas.food import MealDraftOut, ReadMealRequest, ReadScaleRequest, WeightReadingOut
from app.services import food

router = APIRouter(prefix="/api/food", tags=["food"])


@router.post("/read-meal", response_model=MealDraftOut)
async def read_meal(
    payload: ReadMealRequest,
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> MealDraftOut:
    """Estimate a meal. Nothing about it is stored."""
    return await food.read_meal(db, user_id=cu.user_id, **payload.model_dump())


@router.post("/read-scale", response_model=WeightReadingOut)
async def read_scale(
    payload: ReadScaleRequest,
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> WeightReadingOut:
    """Read the weight off a scale photo. Nothing about it is stored."""
    return await food.read_scale(db, user_id=cu.user_id, **payload.model_dump())
