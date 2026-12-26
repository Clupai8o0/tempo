"""Device/account plumbing, deliberately absent from the training MCP tools."""

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import CurrentUser, current_user, get_db
from app.core import errors
from app.schemas.sync import PullOut, PushIn, PushOut
from app.services import sync

router = APIRouter(prefix="/api/sync", tags=["sync"])


@router.get("", response_model=PullOut)
async def pull(
    after: int = Query(default=0, ge=0, le=9223372036854775807),
    limit: int = Query(default=50, ge=1, le=100),
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> PullOut:
    if "workouts.read" not in cu.scopes:
        raise errors.forbidden("workouts.read scope required")
    return await sync.pull(db, cu.user_id, after, limit)


@router.post("", response_model=PushOut, response_model_exclude_none=True)
async def push(
    payload: PushIn,
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> PushOut:
    if "workouts.write" not in cu.scopes:
        raise errors.forbidden("workouts.write scope required")
    return await sync.push(db, cu.user_id, payload.moves, payload.workouts)
