"""Current-user profile (`GET /api/me`)."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import CurrentUser, current_user, get_db
from app.auth.session import clear_session_cookie
from app.core import errors
from app.schemas.users import MeOut, MeUpdate
from app.services import users

router = APIRouter(prefix="/api", tags=["me"])


@router.get("/me", response_model=MeOut)
async def read_me(
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> MeOut:
    user = await users.get(db, cu.user_id)
    return MeOut.model_validate(user)


@router.patch("/me", response_model=MeOut)
async def update_me(
    payload: MeUpdate,
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> MeOut:
    user = await users.update_preferences(db, cu.user_id, unit_pref=payload.unit_pref)
    return MeOut.model_validate(user)


@router.delete("/me", status_code=204)
async def delete_me(
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> Response:
    if "workouts.write" not in cu.scopes:
        raise errors.forbidden("workouts.write scope required")
    await users.delete_account(db, cu.user_id, client_id=cu.client_id)
    response = Response(status_code=204)
    clear_session_cookie(response)
    return response
