"""Backfill order and trigger behavior on real migrated PostgreSQL tables."""

from __future__ import annotations

import uuid
from collections.abc import Iterator

import asyncpg
import pytest

from tests import _dbadmin


@pytest.fixture
def old_sync_db() -> Iterator[str]:
    name = "tempo_test_sync_migration"
    _dbadmin.create_database(name)
    url = _dbadmin.url_for(name)
    _dbadmin.upgrade(url, "0010_ai_calls_machine")
    try:
        yield url
    finally:
        _dbadmin.drop_database(name)


async def test_backfill_trigger_ignores_and_down_up(old_sync_db: str) -> None:
    conn = await asyncpg.connect(old_sync_db)
    user, other, global_id, own, session, child = [uuid.uuid4() for _ in range(6)]
    try:
        await conn.execute(
            "INSERT INTO users(id,email,google_sub) VALUES($1,'one@test','one'),($2,'two@test','two')",
            user,
            other,
        )
        await conn.execute(
            "INSERT INTO exercises(id,name,slug,created_by_user_id) VALUES($1,'Global','global',NULL),($2,'Mine','mine',$3)",
            global_id,
            own,
            user,
        )
        await conn.execute(
            "INSERT INTO workout_sessions(id,user_id,performed_at) VALUES($1,$2,'2026-01-01')",
            session,
            user,
        )
        await conn.execute(
            "INSERT INTO exercise_sets(id,user_id,session_id,exercise_id,set_number) VALUES($1,$2,$3,$4,1)",
            child,
            user,
            session,
            own,
        )
        _dbadmin.upgrade(old_sync_db)
        assert await conn.fetchval("SELECT rev FROM exercises WHERE id=$1", global_id) == 0
        assert await conn.fetchval("SELECT rev FROM exercises WHERE id=$1", own) == 1
        assert await conn.fetchval("SELECT rev FROM workout_sessions WHERE id=$1", session) == 2
        assert await conn.fetchval("SELECT rev FROM exercise_sets WHERE id=$1", child) == 3
        assert await conn.fetchval("SELECT rev FROM user_sync WHERE user_id=$1", user) == 3
        assert await conn.fetchval("SELECT rev FROM user_sync WHERE user_id=$1", other) == 0
        await conn.execute(
            "UPDATE exercise_sets SET rev=9000, is_pr=true, pr_type='first_log' WHERE id=$1", child
        )
        await conn.execute(
            "UPDATE exercises SET rev=9000, illustration_status='ready', illustration_meta='{}', updated_at=now() WHERE id=$1",
            own,
        )
        assert await conn.fetchval("SELECT rev FROM exercise_sets WHERE id=$1", child) == 3
        assert await conn.fetchval("SELECT rev FROM exercises WHERE id=$1", own) == 1
        assert await conn.fetchval("SELECT rev FROM user_sync WHERE user_id=$1", user) == 3
        await conn.execute(
            "UPDATE workout_sessions SET notes='real', rev=9000 WHERE id=$1", session
        )
        assert await conn.fetchval("SELECT rev FROM workout_sessions WHERE id=$1", session) == 4
        await conn.execute(
            "UPDATE exercises SET name='Catalogue change', rev=100 WHERE id=$1", global_id
        )
        assert await conn.fetchval("SELECT rev FROM exercises WHERE id=$1", global_id) == 0
        new = await conn.fetchval(
            "INSERT INTO workout_sessions(user_id,performed_at,rev) VALUES($1,now(),9000) RETURNING rev",
            user,
        )
        assert new == 5
        client = await conn.fetchrow("SELECT * FROM oauth_clients WHERE client_id='tempo-ios'")
        assert client["redirect_uris"] == ["com.clupai.tempo:/oauth/callback"]
        assert client["client_name"] == "Tempo for iPhone" and not client["is_dynamic"]
        _dbadmin.downgrade(old_sync_db, "0010_ai_calls_machine")
        assert "user_sync" not in _dbadmin.public_tables(old_sync_db)
        assert (
            await conn.fetchval(
                "SELECT count(*) FROM pg_trigger WHERE tgname='exercise_sets_sync_rev'"
            )
            == 0
        )
        _dbadmin.upgrade(old_sync_db)
        assert (
            await conn.fetchval("SELECT count(*) FROM oauth_clients WHERE client_id='tempo-ios'")
            == 1
        )
    finally:
        await conn.close()
