"""Two requests about one sign-in at the same moment, on two real connections."""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncIterator, Awaitable
from typing import Any

import pytest
import pytest_asyncio
from app.core.config import get_settings
from app.core.db import make_asyncpg_url
from app.models import User
from app.services import connections, oauth
from sqlalchemy import delete, text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

APP = oauth.APP_CLIENT_ID


@pytest_asyncio.fixture
async def maker(_migrated_db: str) -> AsyncIterator[async_sessionmaker[AsyncSession]]:
    url, args = make_asyncpg_url(_migrated_db)
    engine = create_async_engine(url, connect_args=args)
    yield async_sessionmaker(engine, expire_on_commit=False)
    await engine.dispose()


@pytest_asyncio.fixture
async def user_id(maker: async_sessionmaker[AsyncSession]) -> AsyncIterator[uuid.UUID]:
    person = uuid.uuid4()
    async with maker() as db:
        db.add(User(id=person, email=f"{person}@test.local", google_sub=str(person)))
        await db.commit()
    yield person
    async with maker() as db:
        await db.execute(delete(User).where(User.id == person))
        await db.commit()


async def sign_in(db: AsyncSession, user_id: uuid.UUID) -> oauth.IssuedTokens:
    tokens = await oauth._issue_token_pair(
        db,
        user_id=user_id,
        client_id=APP,
        scope="workouts.read workouts.write",
        resource=get_settings().mcp_resource,
    )
    await db.commit()
    return tokens


async def renew(db: AsyncSession, token: str) -> oauth.IssuedTokens:
    return await oauth.refresh_access_token(db, refresh_token=token, client_id=APP)


async def after_the_first(
    first: AsyncSession, second: AsyncSession, late: Awaitable[Any]
) -> asyncio.Future[Any]:
    """Start `late` on the second connection, wait until the first one holds it up, then let go."""
    pid = (await second.execute(text("SELECT pg_backend_pid()"))).scalar_one()
    task = asyncio.ensure_future(late)
    async with asyncio.timeout(5):
        while not (  # noqa: ASYNC110 - observe a database lock across two connections
            await first.execute(text("SELECT cardinality(pg_blocking_pids(:pid))"), {"pid": pid})
        ).scalar_one():
            await asyncio.sleep(0.01)
    await first.commit()
    return task


async def test_two_renewals_at_once_keep_the_sign_in(
    maker: async_sessionmaker[AsyncSession], user_id: uuid.UUID
) -> None:
    async with maker() as first, maker() as second:
        old = await sign_in(first, user_id)
        new = await renew(first, old.refresh_token)
        late = await after_the_first(first, second, renew(second, old.refresh_token))
        with pytest.raises(oauth.OAuthError) as refused:
            await late
        assert refused.value.error == "invalid_grant"
        await second.commit()
        newer = await renew(first, new.refresh_token)
        await first.commit()
        # Sent again later it is a stolen token, and everything ends.
        with pytest.raises(oauth.OAuthError):
            await renew(second, old.refresh_token)
        await second.commit()
        with pytest.raises(oauth.OAuthError):
            await renew(first, newer.refresh_token)


async def test_disconnecting_during_a_renewal_ends_the_new_tokens_too(
    maker: async_sessionmaker[AsyncSession], user_id: uuid.UUID
) -> None:
    async with maker() as first, maker() as second:
        old = await sign_in(first, user_id)
        new = await renew(first, old.refresh_token)
        late = await after_the_first(
            first, second, connections.revoke_connection(second, user_id=user_id, client_id=APP)
        )
        assert (await late).revoked_refresh == 1
        await second.commit()
        resource = get_settings().mcp_resource
        assert (
            await oauth.resolve_access_token(
                first, token=new.access_token, required_resource=resource
            )
            is None
        )
