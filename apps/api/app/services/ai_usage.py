"""The cap on model reads: photo, text and scale share one count per rolling 24 hours."""

from __future__ import annotations

import math
import uuid
from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import clock, errors
from app.core.config import get_settings
from app.models import AiCall, User

WINDOW = timedelta(hours=24)


async def reserve(db: AsyncSession, *, user_id: uuid.UUID, kind: str) -> None:
    """Count one read and **commit**, before the caller touches the network.

    Committing here is deliberate: a read that then fails still counts, and neither the lock nor
    a database connection is held while the model thinks. The per-user advisory lock serializes
    count-then-insert, so parallel requests cannot pass the cap.
    """
    await db.execute(
        select(func.pg_advisory_xact_lock(func.hashtextextended(f"ai_calls:{user_id}", 0)))
    )
    if await db.get(User, user_id) is None:
        raise errors.unauthorized("Authentication required")
    # Read the clock after the lock: a request may have waited for it.
    now = clock.now()
    used = list(
        await db.scalars(
            select(AiCall.created_at)
            .where(AiCall.user_id == user_id, AiCall.created_at >= now - WINDOW)
            .order_by(AiCall.created_at)
        )
    )
    limit = get_settings().food_ai_daily_limit
    if len(used) >= limit:
        frees = used[len(used) - limit] + WINDOW
        raise errors.rate_limited(
            f"You've hit the limit of {limit} AI reads in 24 hours. "
            "Try again when an earlier read is more than 24 hours old.",
            retry_after=max(1, math.ceil((frees - now).total_seconds())),
        )
    db.add(AiCall(user_id=user_id, kind=kind, created_at=now))
    await db.commit()
