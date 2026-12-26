"""The one lock every writer of someone's training takes, before any row of it."""

from __future__ import annotations

import uuid

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import UserSync


async def lock_user(db: AsyncSession, user_id: uuid.UUID) -> None:
    """Hold this person's revision counter until the transaction ends.

    The triggers of migration 0011 take the same row for every write, so taking it first keeps one
    lock order everywhere: a sync upload and a chat edit wait for each other instead of deadlocking.
    """
    await db.execute(pg_insert(UserSync).values(user_id=user_id).on_conflict_do_nothing())
    await db.execute(select(UserSync.rev).where(UserSync.user_id == user_id).with_for_update())
