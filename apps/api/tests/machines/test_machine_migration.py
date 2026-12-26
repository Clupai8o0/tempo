"""The kind constraint accepts machines and rolls back safely with existing rows."""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import Iterator

import asyncpg
import pytest
from app.models.ai_call import AI_CALL_KINDS

from tests import _dbadmin


@pytest.fixture
def machine_migration_db() -> Iterator[str]:
    dbname = f"tempo_test_machine_{uuid.uuid4().hex}"
    _dbadmin.create_database(dbname)
    try:
        yield _dbadmin.url_for(dbname)
    finally:
        _dbadmin.drop_database(dbname)


async def test_machine_constraint_upgrade_and_downgrade(machine_migration_db: str) -> None:
    url = machine_migration_db
    _dbadmin.upgrade(url, "0009_ai_calls")
    user_id = uuid.uuid4()

    async def _insert(kind: str) -> None:
        conn = await asyncpg.connect(url)
        try:
            await conn.execute(
                "INSERT INTO ai_calls (user_id, kind) VALUES ($1, $2)", user_id, kind
            )
        finally:
            await conn.close()

    conn = await asyncpg.connect(url)
    try:
        await conn.execute(
            "INSERT INTO users (id, email, google_sub) VALUES ($1, 'machine@test.local', 'machine')",
            user_id,
        )
    finally:
        await conn.close()
    for kind in ("meal_photo", "meal_text", "scale"):
        await _insert(kind)
    with pytest.raises(asyncpg.CheckViolationError):
        await _insert("machine")

    _dbadmin.upgrade(url, "head")
    await _insert("machine")
    assert AI_CALL_KINDS == ("meal_photo", "meal_text", "scale", "machine")
    assert _dbadmin.check_constraints(url, "ai_calls") == {"ai_calls_kind_check"}
    with pytest.raises(asyncpg.CheckViolationError):
        await _insert("unknown")

    _dbadmin.downgrade(url, "0009_ai_calls")
    conn = await asyncpg.connect(url)
    try:
        assert await conn.fetchval("SELECT count(*) FROM ai_calls WHERE kind = 'machine'") == 0
        assert await conn.fetchval("SELECT count(*) FROM ai_calls") == 3
    finally:
        await conn.close()
    assert _dbadmin.check_constraints(url, "ai_calls") == {"ai_calls_kind_check"}
    with pytest.raises(asyncpg.CheckViolationError):
        await _insert("machine")
    await _insert("scale")
    _dbadmin.upgrade(url, "head")
    await _insert("machine")


async def test_downgrade_waits_for_an_inflight_machine_reservation(
    machine_migration_db: str,
) -> None:
    url = machine_migration_db
    # Test 0010's lock, without later downgrades waiting on unrelated foreign keys first.
    _dbadmin.upgrade(url, "0010_ai_calls_machine")
    conn = await asyncpg.connect(url)
    user_id = uuid.uuid4()
    await conn.execute(
        "INSERT INTO users (id, email, google_sub) VALUES ($1, 'machine@test.local', 'machine')",
        user_id,
    )
    transaction = conn.transaction()
    await transaction.start()
    await conn.execute("INSERT INTO ai_calls (user_id, kind) VALUES ($1, 'machine')", user_id)
    downgrade = asyncio.create_task(asyncio.to_thread(_dbadmin.downgrade, url, "0009_ai_calls"))
    try:
        # Let the downgrade reach its exclusive lock while this reservation is uncommitted.
        # Deleting before waiting would miss this row and fail when the old check is restored.
        async with asyncio.timeout(10):
            while not await conn.fetchval(
                "SELECT EXISTS (SELECT 1 FROM pg_locks WHERE relation = 'ai_calls'::regclass "
                "AND mode = 'AccessExclusiveLock' AND NOT granted)"
            ):
                if downgrade.done():
                    await downgrade
                    pytest.fail("The downgrade never waited for the reservation")
                await asyncio.sleep(0.01)
            await transaction.commit()
            await downgrade
        assert await conn.fetchval("SELECT count(*) FROM ai_calls WHERE kind = 'machine'") == 0
    finally:
        if conn.is_in_transaction():
            await transaction.rollback()
        await asyncio.gather(downgrade, return_exceptions=True)
        await conn.close()
