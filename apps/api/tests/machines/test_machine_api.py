"""Machine routes, authentication, input privacy and the shared rolling cap."""

from __future__ import annotations

import asyncio
import base64
import logging
from collections.abc import Callable
from datetime import UTC, datetime, timedelta
from typing import Any, Literal

import pytest
from app.core import clock
from app.core.db import make_asyncpg_url
from app.core.errors import ErrorKind, ServiceError
from app.models import AiCall, User
from app.services import food, machines
from httpx import AsyncClient
from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from tests._authhelp import session_cookies
from tests._factories import make_user
from tests.food.conftest import NOT_FOOD, FakeModel
from tests.machines.conftest import PHOTO, STACK

SettingsEnv = Callable[[str, str], None]
PATH = "/api/machines/read"


async def _kinds(db: AsyncSession) -> list[str]:
    return sorted(await db.scalars(select(AiCall.kind)))


@pytest.mark.parametrize("kind", ["stack", "dumbbells", "unmarked", "plates", "none"])
async def test_each_kind_has_the_exact_response(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel, kind: str
) -> None:
    model.reply = STACK | {"kind": kind}
    response = await app_client.post(PATH, json=PHOTO)
    assert response.status_code == 200, response.text
    expected = (
        STACK | {"kind": kind}
        if kind in ("stack", "dumbbells")
        else {"kind": kind, "unit": None, "weights": [], "add_on": None, "sure": False}
    )
    assert response.json() == expected
    assert await _kinds(db_session) == ["machine"]


@pytest.mark.parametrize("prefer_unit", [None, "kg", "lb"])
async def test_preferred_unit_reaches_the_prompt_without_converting_the_reply(
    app_client: AsyncClient, model: FakeModel, prefer_unit: Literal["kg", "lb"] | None
) -> None:
    body = PHOTO if prefer_unit is None else PHOTO | {"prefer_unit": prefer_unit}
    model.reply = STACK | {"unit": "lb", "weights": [20, 40, 60]}
    response = await app_client.post(PATH, json=body)
    assert response.status_code == 200, response.text
    assert response.json()["weights"] == [20, 40, 60]
    assert response.json()["unit"] == "lb"
    prompt = model.body["messages"][0]["content"][-1]["text"]
    assert prompt == machines.machine_prompt(prefer_unit or "kg")


@pytest.mark.parametrize(
    "body",
    [
        {},
        {"image_base64": None, "media_type": None},
        {"image_base64": "a" * 100},
        {"media_type": "image/jpeg"},
        PHOTO | {"media_type": "image/gif"},
        PHOTO | {"image_base64": "!" * 100},
        PHOTO | {"image_base64": "a" * 96},
        PHOTO | {"prefer_unit": "st"},
        PHOTO | {"prefer_unit": None},
        PHOTO | {"image_base64": 42},
        PHOTO | {"media_type": 42},
        PHOTO | {"extra": "not allowed"},
        {"imageBase64": "a" * 100},
    ],
)
async def test_bad_input_costs_nothing(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel, body: dict[str, Any]
) -> None:
    response = await app_client.post(PATH, json=body)
    assert response.status_code == 422, response.text
    assert model.requests == []
    assert await _kinds(db_session) == []


async def test_validation_precedes_the_key_check(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel, settings_env: SettingsEnv
) -> None:
    settings_env("ANTHROPIC_API_KEY", "")
    response = await app_client.post(PATH, json=PHOTO | {"image_base64": "!" * 100})
    assert response.status_code == 422
    assert model.requests == []
    assert await _kinds(db_session) == []


async def test_too_large_image_costs_nothing_and_the_exact_limit_is_allowed(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel
) -> None:
    over = base64.b64encode(bytes(3 * 1024 * 1024 + 1)).decode()
    response = await app_client.post(PATH, json=PHOTO | {"image_base64": over})
    assert response.status_code == 422
    assert response.json()["error"]["message"] == "The photo must be 3 MB or smaller."
    assert len(response.content) < 500
    assert model.requests == []
    assert await _kinds(db_session) == []
    exact = base64.b64encode(bytes(3 * 1024 * 1024)).decode()
    response = await app_client.post(PATH, json=PHOTO | {"image_base64": exact})
    assert response.status_code == 200, response.text


@pytest.mark.parametrize("image", [["secret photo"], "secret-photo!" * 10])
async def test_rejected_photo_is_never_echoed_or_logged(
    app_client: AsyncClient,
    db_session: AsyncSession,
    model: FakeModel,
    caplog: pytest.LogCaptureFixture,
    image: Any,
) -> None:
    caplog.set_level(logging.DEBUG)
    response = await app_client.post(PATH, json=PHOTO | {"image_base64": image})
    assert response.status_code == 422
    assert "secret" not in response.text
    logged = " ".join(f"{r.getMessage()} {r.__dict__}" for r in caplog.records)
    assert "secret" not in logged
    assert model.requests == []
    assert await _kinds(db_session) == []


async def test_auth_and_csrf(
    unauth_client: AsyncClient, db_session: AsyncSession, model: FakeModel
) -> None:
    assert (await unauth_client.post(PATH, json=PHOTO)).status_code == 401
    user = await make_user(db_session)
    response = await unauth_client.post(PATH, json=PHOTO, cookies=session_cookies(user.id))
    assert response.status_code == 403
    assert model.requests == []
    assert await _kinds(db_session) == []
    response = await unauth_client.post(
        PATH, json=PHOTO, cookies=session_cookies(user.id), headers={"X-Tempo-Client": "test"}
    )
    assert response.status_code == 200, response.text


async def test_missing_key_costs_nothing(
    app_client: AsyncClient, db_session: AsyncSession, model: FakeModel, settings_env: SettingsEnv
) -> None:
    settings_env("ANTHROPIC_API_KEY", "")
    response = await app_client.post(PATH, json=PHOTO)
    assert response.status_code == 503
    assert response.json()["error"] == {
        "kind": "unavailable",
        "message": "AI reading isn't set up on this server yet.",
    }
    assert model.requests == []
    assert await _kinds(db_session) == []


async def test_food_and_machine_reads_share_the_rolling_cap(
    app_client: AsyncClient,
    db_session: AsyncSession,
    model: FakeModel,
    settings_env: SettingsEnv,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    settings_env("FOOD_AI_DAILY_LIMIT", "2")
    start = datetime(2026, 12, 26, tzinfo=UTC)
    now = start
    monkeypatch.setattr(clock, "now", lambda: now)
    model.reply = NOT_FOOD
    assert (await app_client.post("/api/food/read-meal", json={"note": "Toast"})).status_code == 200
    now = start + timedelta(hours=1)
    model.stop_reason = "refusal"
    assert (await app_client.post(PATH, json=PHOTO)).status_code == 503
    assert await _kinds(db_session) == ["machine", "meal_text"]
    model.stop_reason = "end_turn"
    now = start + timedelta(hours=2)
    for path in (PATH, "/api/food/read-scale"):
        response = await app_client.post(path, json=PHOTO)
        assert response.status_code == 429
        assert response.headers["retry-after"] == str(22 * 3600)
    assert len(model.requests) == 2
    now = start + timedelta(hours=24, seconds=1)
    model.reply = STACK
    assert (await app_client.post(PATH, json=PHOTO)).status_code == 200
    assert await _kinds(db_session) == ["machine", "machine", "meal_text"]


async def test_parallel_food_and_machine_reads_cannot_pass_the_cap(
    _migrated_db: str, model: FakeModel, settings_env: SettingsEnv
) -> None:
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
    # The reply validates as either raw shape; each normalizer uses only its own fields.
    model.reply = STACK | NOT_FOOD

    async def _read(index: int) -> ErrorKind | None:
        async with maker() as db:
            try:
                if index % 2:
                    await machines.read_machine(
                        db,
                        user_id=user.id,
                        image_base64=PHOTO["image_base64"],
                        media_type=PHOTO["media_type"],
                    )
                else:
                    await food.read_meal(db, user_id=user.id, note="Toast")
            except ServiceError as exc:
                return exc.kind
        return None

    try:
        results = await asyncio.gather(*(_read(i) for i in range(10)))
        assert results.count(None) == 3
        assert results.count(ErrorKind.RATE_LIMITED) == 7
        assert len(model.requests) == 3
        assert len(seen) == 3 and min(seen) >= 1
        async with maker() as db:
            query = select(func.count()).select_from(AiCall).where(AiCall.user_id == user.id)
            assert await db.scalar(query) == 3
    finally:
        async with maker() as db:
            await db.execute(delete(User).where(User.id == user.id))
            await db.commit()
        await engine.dispose()
