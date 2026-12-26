"""Read the printed weights on a gym machine."""

from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import CurrentUser, current_user, get_db
from app.schemas.machines import MachineReadingOut, ReadMachineRequest
from app.services import machines

router = APIRouter(prefix="/api/machines", tags=["machines"])


@router.post("/read", response_model=MachineReadingOut)
async def read_machine(
    payload: ReadMachineRequest,
    cu: CurrentUser = Depends(current_user),
    db: AsyncSession = Depends(get_db, scope="function"),
) -> MachineReadingOut:
    """Read machine settings from a photo. Nothing about the photo is stored."""
    return await machines.read_machine(db, user_id=cu.user_id, **payload.model_dump())
