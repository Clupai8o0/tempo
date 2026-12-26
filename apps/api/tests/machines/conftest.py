"""Machine reads use the same fake transport as food. No test reaches the provider."""

from __future__ import annotations

from collections.abc import Callable, Iterator
from typing import Any

import httpx
import pytest
from app.core.config import get_settings
from app.services import photo_ai

from tests.food.conftest import FakeModel

STACK: dict[str, Any] = {
    "kind": "stack",
    "unit": "kg",
    "weights": [10, 20, 30, 40],
    "add_on": 2.5,
    "sure": True,
}
PHOTO = {"image_base64": "a" * 100, "media_type": "image/jpeg"}


@pytest.fixture(autouse=True)
def model(monkeypatch: pytest.MonkeyPatch) -> Iterator[FakeModel]:
    monkeypatch.setenv("ANTHROPIC_API_KEY", "test-key")
    monkeypatch.setenv("FOOD_AI_MODEL", "")
    monkeypatch.setenv("FOOD_AI_DAILY_LIMIT", "")
    monkeypatch.setattr(photo_ai, "RETRY_DELAY_SECONDS", 0)
    get_settings.cache_clear()
    fake = FakeModel()
    fake.reply = STACK.copy()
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
