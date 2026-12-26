"""Every food test talks to a fake model: nothing here can reach the network."""

from __future__ import annotations

import json
from collections.abc import Awaitable, Callable, Iterator
from typing import Any

import httpx
import pytest
from app.core.config import get_settings
from app.services import photo_ai

NOT_FOOD: dict[str, Any] = {
    "isFood": False,
    "title": "",
    "estimateKcal": 0,
    "items": [],
    "questions": [],
}


class FakeModel:
    """Records requests and answers with whatever the test queued."""

    def __init__(self) -> None:
        self.requests: list[httpx.Request] = []
        self.reply: Any = NOT_FOOD
        self.stop_reason = "end_turn"
        self.status = 200
        self.error: Exception | None = None
        self.before_reply: Callable[[], Awaitable[None]] | None = None

    async def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if self.before_reply is not None:
            await self.before_reply()
        if self.error is not None:
            raise self.error
        text = self.reply if isinstance(self.reply, str) else json.dumps(self.reply)
        return httpx.Response(
            self.status,
            json={"stop_reason": self.stop_reason, "content": [{"type": "text", "text": text}]},
        )

    @property
    def body(self) -> dict[str, Any]:
        data: dict[str, Any] = json.loads(self.requests[-1].content)
        return data


@pytest.fixture(autouse=True)
def model(monkeypatch: pytest.MonkeyPatch) -> Iterator[FakeModel]:
    monkeypatch.setenv("ANTHROPIC_API_KEY", "test-key")
    monkeypatch.setenv("FOOD_AI_MODEL", "")
    monkeypatch.setenv("FOOD_AI_DAILY_LIMIT", "")
    monkeypatch.setattr(photo_ai, "RETRY_DELAY_SECONDS", 0)
    get_settings.cache_clear()
    fake = FakeModel()
    photo_ai.set_transport(httpx.MockTransport(fake))
    yield fake
    photo_ai.set_transport(None)
    get_settings.cache_clear()


@pytest.fixture
def settings_env(monkeypatch: pytest.MonkeyPatch) -> Callable[[str, str], None]:
    def _set(name: str, value: str) -> None:
        monkeypatch.setenv(name, value)
        get_settings.cache_clear()

    return _set
