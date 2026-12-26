"""User lookups + a development-account helper.

Real request auth is Google OIDC (session cookie) or an OAuth bearer token as of Phase 3 —
``api.deps.current_user`` no longer uses the stub. :func:`ensure_dev_user` survives only as a
**test/local-dev convenience** (idempotently provisioning a real ``users`` row so FK-bearing
writes work); it is not wired into any production code path.
"""

from __future__ import annotations

import uuid

from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import errors
from app.models import (
    Exercise,
    ExerciseSet,
    PersonalRecord,
    PersonalRecordHistory,
    PlannedSet,
    User,
)
from app.services.locks import lock_user
from app.services.oauth import APP_CLIENT_ID

# Sentinel identity for the stubbed dev user (never a real Google account).
DEV_EMAIL = "dev@tempo.local"
DEV_GOOGLE_SUB = "dev-stub-user"
DEV_NAME = "Dev User"


async def ensure_dev_user(db: AsyncSession) -> User:
    """Return the singleton dev/test user, creating it on first use (race-safe upsert)."""
    await db.execute(
        pg_insert(User)
        .values(email=DEV_EMAIL, google_sub=DEV_GOOGLE_SUB, name=DEV_NAME)
        .on_conflict_do_update(
            index_elements=[User.google_sub],
            set_={"last_login_at": func.now()},
        )
    )
    await db.flush()
    return (await db.execute(select(User).where(User.google_sub == DEV_GOOGLE_SUB))).scalar_one()


async def get(db: AsyncSession, user_id: uuid.UUID) -> User:
    """Fetch a user by id, or raise ``not_found``."""
    user = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
    if user is None:
        raise errors.not_found("User not found")
    return user


async def exists(db: AsyncSession, user_id: uuid.UUID) -> bool:
    return (
        await db.execute(select(User.id).where(User.id == user_id))
    ).scalar_one_or_none() is not None


# Display-unit preference (weights are always stored in kg; lb is a UI-only conversion — docs/02).
_UNIT_PREFS = frozenset({"kg", "lb"})


async def update_preferences(db: AsyncSession, user_id: uuid.UUID, *, unit_pref: str) -> User:
    """Update the user's display preferences (Settings → units toggle, docs/07)."""
    if unit_pref not in _UNIT_PREFS:
        raise errors.validation("unit_pref must be 'kg' or 'lb'", unit_pref=unit_pref)
    user = await get(db, user_id)
    user.unit_pref = unit_pref
    await db.flush()
    await db.refresh(user)
    return user


async def delete_account(
    db: AsyncSession, user_id: uuid.UUID, *, client_id: str | None = None
) -> None:
    """Delete dependents before custom moves, whose reference FKs intentionally restrict deletes."""
    if client_id not in (None, APP_CLIENT_ID):
        raise errors.forbidden("Only the account owner can delete this account")
    await get(db, user_id)
    await lock_user(db, user_id)
    for model in (PlannedSet, PersonalRecordHistory, PersonalRecord, ExerciseSet):
        await db.execute(delete(model).where(model.user_id == user_id))
    await db.execute(delete(Exercise).where(Exercise.created_by_user_id == user_id))
    # The remaining owned tables have ON DELETE CASCADE, including tokens and usage.
    await db.execute(delete(User).where(User.id == user_id))
    await db.flush()
