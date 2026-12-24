"""The routes and the usage cap (from nomnom's usage.test.ts and meals.test.ts)."""

from __future__ import annotations

import asyncio
import base64
from collections.abc import Callable
from datetime import UTC, datetime, timedelta

import pytest
from app.core import clock
from app.core.db import make_asyncpg_url
from app.core.errors import ErrorKind, ServiceError
from app.models import AiCall, User
from app.services import food, users
from httpx import AsyncClient
from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from tests._authhelp import session_cookies
from tests._factories import make_user
from tests.food.conftest import FakeModel

PHOTO = {"image_base64": "a" * 100, "media_type": "image/jpeg"}
SettingsEnv = Callable[[str, str], None]


async def _kinds(db: AsyncSession) -> list[str]:
    return sorted(await db.scalars(select(AiCall.kind)))


async def test_read_meal_and_scale_responses(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel
) -> None:
    model.reply = {
        "isFood": True,
        "title": "Toast",
        "estimateKcal": 200,
        "items": [{"name": "Toast", "kcal": 200}],
        "questions": [
            {
                "text": "Butter?",
                "options": [
                    {"label": "As described", "kcalDelta": 0},
                    {"label": "Yes", "kcalDelta": 70},
                ],
            }
        ],
    }
    response = await app_client.post("/api/food/read-meal", json={"note": "  Toast  "})
    assert response.status_code == 200, response.text
    assert response.json() == {
        "is_food": True,
        "title": "Toast",
        "estimate_kcal": 200,
        "items": [{"name": "Toast", "kcal": 200}],
        "questions": [
            {
                "id": "q1",
                "text": "Butter?",
                "options": [
                    {"label": "As described", "kcal_delta": 0},
                    {"label": "Yes", "kcal_delta": 70},
                ],
                "default_index": 0,
            }
        ],
    }
    assert model.body["messages"][0]["content"][0]["text"].endswith("<note>\nToast\n</note>")

    response = await app_client.post("/api/food/read-meal", json=PHOTO | {"note": "Cooked"})
    assert response.status_code == 200, response.text

    model.reply = {"value": 172.4, "unit": "lb", "shownAs": "172.4 lb"}
    response = await app_client.post(
        "/api/food/read-scale", json=PHOTO | {"media_type": "image/webp"}
    )
    assert response.json() == {"kg": 78.2, "shown_as": "172.4 lb"}
    assert await _kinds(db_session) == ["meal_photo", "meal_text", "scale"]


async def test_a_rejected_photo_is_not_sent_back(app_client: AsyncClient, model: FakeModel) -> None:
    response = await app_client.post("/api/food/read-meal", json={"image_base64": ["secret photo"]})
    assert response.status_code == 422
    assert "secret photo" not in response.text
    assert response.json()["error"]["details"][0]["loc"] == ["body", "image_base64"]


@pytest.mark.parametrize(
    "body",
    [
        {},
        {"note": " \n\t "},
        {"note": "a" * 501},
        {"image_base64": "a" * 100},
        {"media_type": "image/jpeg", "note": "Toast"},
        {"image_base64": "a" * 100, "media_type": "image/gif"},
        {"image_base64": "!" * 100, "media_type": "image/png"},
        {"image_base64": "a" * 96, "media_type": "image/png"},
        {"imageBase64": "a" * 100, "note": "Toast"},
    ],
)
async def test_bad_input_costs_nothing(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel, body: dict[str, str]
) -> None:
    response = await app_client.post("/api/food/read-meal", json=body)
    assert response.status_code == 422, response.text
    assert model.requests == []
    assert await _kinds(db_session) == []


@pytest.mark.parametrize("path", ["/api/food/read-meal", "/api/food/read-scale"])
async def test_too_large_image(app_client: AsyncClient, model: FakeModel, path: str) -> None:
    over = base64.b64encode(bytes(3 * 1024 * 1024 + 1)).decode()
    response = await app_client.post(path, json=PHOTO | {"image_base64": over})
    assert response.status_code == 422
    assert response.json()["error"]["message"] == "The photo must be 3 MB or smaller."
    assert len(response.content) < 500
    assert model.requests == []
    exact = base64.b64encode(bytes(3 * 1024 * 1024)).decode()
    model.reply = {"value": None, "unit": None, "shownAs": None} if "scale" in path else model.reply
    response = await app_client.post(path, json=PHOTO | {"image_base64": exact})
    assert response.status_code == 200, response.text


@pytest.mark.parametrize("path", ["/api/food/read-meal", "/api/food/read-scale"])
async def test_auth_and_csrf(
    unauth_client: AsyncClient, db_session: AsyncSession, model: FakeModel, path: str
) -> None:
    assert (await unauth_client.post(path, json=PHOTO)).status_code == 401
    user = await make_user(db_session)
    response = await unauth_client.post(path, json=PHOTO, cookies=session_cookies(user.id))
    assert response.status_code == 403
    assert model.requests == []


@pytest.mark.parametrize("path", ["/api/food/read-meal", "/api/food/read-scale"])
async def test_missing_key(
    app_client: AsyncClient,
    db_session: AsyncSession,
    model: FakeModel,
    settings_env: SettingsEnv,
    path: str,
) -> None:
    settings_env("ANTHROPIC_API_KEY", "")
    response = await app_client.post(path, json=PHOTO)
    assert response.status_code == 503
    assert response.json()["error"]["kind"] == "unavailable"
    assert model.requests == []
    assert await _kinds(db_session) == []


async def test_failed_read_counts_and_the_cap_answers_429(
    app_client: AsyncClient,
    db_session: AsyncSession,
    model: FakeModel,
    settings_env: SettingsEnv,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    settings_env("FOOD_AI_DAILY_LIMIT", "2")
    start = datetime(2026, 11, 25, 16, 30, tzinfo=UTC)
    now = start
    monkeypatch.setattr(clock, "now", lambda: now)

    model.stop_reason = "refusal"
    assert (await app_client.post("/api/food/read-meal", json={"note": "a"})).status_code == 503
    model.stop_reason = "end_turn"
    now = start + timedelta(hours=1)
    assert (await app_client.post("/api/food/read-meal", json=PHOTO)).status_code == 200

    now = start + timedelta(hours=2)
    calls = len(model.requests)
    response = await app_client.post("/api/food/read-scale", json=PHOTO)
    assert response.status_code == 429
    assert response.headers["retry-after"] == str(22 * 3600)
    assert response.json()["error"] == {
        "kind": "rate_limited",
        "message": "You've hit the limit of 2 AI reads in 24 hours. "
        "Try again when an earlier read is more than 24 hours old.",
    }
    assert len(model.requests) == calls
    assert await _kinds(db_session) == ["meal_photo", "meal_text"]

    # The window rolls: the first read falls out, the rejected one was never counted.
    now = start + timedelta(hours=24, seconds=1)
    assert (await app_client.post("/api/food/read-meal", json={"note": "a"})).status_code == 200


@pytest.mark.parametrize("value", ["", "0", "-3", "lots"])
def test_bad_limit_means_the_default(settings_env: SettingsEnv, value: str) -> None:
    from app.core.config import get_settings

    settings_env("FOOD_AI_DAILY_LIMIT", value)
    assert get_settings().food_ai_daily_limit == 60


async def test_the_cap_is_per_user(
    app_client: AsyncClient, db_session: AsyncSession, settings_env: SettingsEnv
) -> None:
    settings_env("FOOD_AI_DAILY_LIMIT", "1")
    other = await make_user(db_session)
    await food.read_meal(db_session, user_id=other.id, note="Toast")
    await users.ensure_dev_user(db_session)
    assert (await app_client.post("/api/food/read-meal", json={"note": "a"})).status_code == 200


async def test_parallel_reads_cannot_pass_the_cap(
    _migrated_db: str, model: FakeModel, settings_env: SettingsEnv
) -> None:
    """Real connections and real commits: the only way to exercise the advisory lock."""
    settings_env("FOOD_AI_DAILY_LIMIT", "3")
    url, connect_args = make_asyncpg_url(_migrated_db)
    engine = create_async_engine(url, connect_args=connect_args, pool_size=12)
    maker = async_sessionmaker(engine, expire_on_commit=False)
    async with maker() as db:
        user = await make_user(db)
        await db.commit()

    seen: list[int] = []

    async def _count_committed() -> None:
        async with maker() as other:
            query = select(func.count()).select_from(AiCall).where(AiCall.user_id == user.id)
            seen.append(await other.scalar(query) or 0)

    model.before_reply = _count_committed

    async def _read() -> ErrorKind | None:
        async with maker() as db:
            try:
                await food.read_meal(db, user_id=user.id, note="Toast")
            except ServiceError as exc:
                return exc.kind
        return None

    try:
        results = await asyncio.gather(*(_read() for _ in range(10)))
        assert results.count(None) == 3
        assert results.count(ErrorKind.RATE_LIMITED) == 7
        assert len(model.requests) == 3
        # Each model call could already see its own reservation from another connection.
        assert len(seen) == 3 and min(seen) >= 1
        async with maker() as db:
            query = select(func.count()).select_from(AiCall).where(AiCall.user_id == user.id)
            assert await db.scalar(query) == 3
    finally:
        async with maker() as db:
            await db.execute(delete(User).where(User.id == user.id))
            await db.commit()
        await engine.dispose()
