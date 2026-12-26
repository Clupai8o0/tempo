"""Shared photo validation and structured model calls.

The photo, note and reply are never stored or logged. Every unusable model reply or
transport failure becomes the same retryable ``unavailable`` error.
"""

from __future__ import annotations

import asyncio
import base64
import binascii
import json
import math
from typing import TYPE_CHECKING, Any

from pydantic import BaseModel

from app.core import errors
from app.core.config import get_settings
from app.core.logging import get_logger

# Keep httpx off the app's import path.
if TYPE_CHECKING:
    import httpx

logger = get_logger("tempo.photo_ai")

API_URL = "https://api.anthropic.com/v1/messages"
API_VERSION = "2023-06-01"
FALLBACK_BETA = "server-side-fallback-2026-07-01"
MAX_TOKENS = 4000
ATTEMPT_TIMEOUT_SECONDS = 50.0
OVERALL_TIMEOUT_SECONDS = 55.0
RETRY_DELAY_SECONDS = 0.5
_ATTEMPTS = 2
_RETRY_STATUSES = frozenset({408, 409, 429})
_UNUSABLE_STOPS = frozenset({"refusal", "max_tokens", "schema_enforcement_failed"})

MEDIA_TYPES = ("image/jpeg", "image/png", "image/webp")
MAX_IMAGE_BYTES = 3 * 1024 * 1024
_MAX_BASE64_CHARS = 4 * math.ceil(MAX_IMAGE_BYTES / 3)
_MIN_BASE64_CHARS = 100


def object_of(properties: dict[str, Any]) -> dict[str, Any]:
    return {
        "type": "object",
        "properties": properties,
        "required": list(properties),
        "additionalProperties": False,
    }


def array_of(items: dict[str, Any]) -> dict[str, Any]:
    return {"type": "array", "items": items}


def nullable(schema: dict[str, Any]) -> dict[str, Any]:
    return {"anyOf": [schema, {"type": "null"}]}


STRING = {"type": "string"}
NUMBER = {"type": "number"}


class Photo(BaseModel):
    """A validated photo: the base64 text exactly as it goes to the model."""

    data: str
    media_type: str


def checked_photo(image_base64: str | None, media_type: str | None) -> Photo | None:
    if image_base64 is None and media_type is None:
        return None
    if image_base64 is None or media_type is None:
        raise errors.validation("Send image_base64 and media_type together.")
    if media_type not in MEDIA_TYPES:
        raise errors.validation("The photo must be a JPEG, PNG or WebP.")
    if len(image_base64) > _MAX_BASE64_CHARS:
        raise errors.validation("The photo must be 3 MB or smaller.")
    try:
        decoded = base64.b64decode(image_base64, validate=True)
    except (binascii.Error, ValueError):
        raise errors.validation("image_base64 is not valid base64.") from None
    if len(decoded) > MAX_IMAGE_BYTES:
        raise errors.validation("The photo must be 3 MB or smaller.")
    if len(image_base64) < _MIN_BASE64_CHARS:
        raise errors.validation("That photo is empty or cut off.")
    return Photo(data=image_base64, media_type=media_type)


# Tests swap in an ``httpx.MockTransport``; ``None`` means the real network.
_transport: httpx.AsyncBaseTransport | None = None


def set_transport(transport: httpx.AsyncBaseTransport | None) -> None:
    global _transport
    _transport = transport


def api_key() -> str:
    """The configured key, or ``unavailable`` when the server has none."""
    secret = get_settings().anthropic_api_key
    key = secret.get_secret_value().strip() if secret is not None else ""
    if not key:
        raise errors.unavailable("AI reading isn't set up on this server yet.")
    return key


async def ask[T: BaseModel](
    photo: Photo | None, prompt: str, schema: dict[str, Any], shape: type[T]
) -> T:
    import httpx

    key = api_key()
    model = get_settings().food_ai_model
    content: list[dict[str, Any]] = []
    if photo is not None:
        source = {"type": "base64", "media_type": photo.media_type, "data": photo.data}
        content.append({"type": "image", "source": source})
    content.append({"type": "text", "text": prompt})
    body: dict[str, Any] = {
        "model": model,
        "max_tokens": MAX_TOKENS,
        "output_config": {"effort": "low", "format": {"type": "json_schema", "schema": schema}},
        "messages": [{"role": "user", "content": content}],
    }
    headers = {"x-api-key": key, "anthropic-version": API_VERSION}
    # Haiku has no server-side fallback, and skipping its thinking saves seconds. Other models
    # may refuse to turn thinking off, so an override gets the fallback instead.
    if model.startswith("claude-haiku-5"):
        body["thinking"] = {"type": "disabled"}
    else:
        body["fallbacks"] = "default"
        headers["anthropic-beta"] = FALLBACK_BETA

    try:
        reply = await _post(body, headers)
        if reply.get("stop_reason") in _UNUSABLE_STOPS:
            raise ValueError(f"stop_reason {reply['stop_reason']}")
        text = [block["text"] for block in reply["content"] if block["type"] == "text"][-1]
        return shape.model_validate(json.loads(text))
    except Exception as exc:
        # The type only: a parse error's message would quote the reply.
        status = exc.response.status_code if isinstance(exc, httpx.HTTPStatusError) else None
        logger.warning("ai read failed", extra={"error": type(exc).__name__, "status": status})
        what = "this photo" if photo is not None else "that"
        raise errors.unavailable(f"Couldn't read {what}. Please try again.") from None


async def _post(body: dict[str, Any], headers: dict[str, str]) -> dict[str, Any]:
    """POST once, and once more after a quick failure, all inside the overall deadline.

    A timed-out attempt is not repeated: it used up the time a second one would need.
    """
    import httpx

    async with asyncio.timeout(OVERALL_TIMEOUT_SECONDS):
        async with httpx.AsyncClient(transport=_transport, timeout=ATTEMPT_TIMEOUT_SECONDS) as http:
            attempt = 1
            while True:
                try:
                    async with asyncio.timeout(ATTEMPT_TIMEOUT_SECONDS):
                        response = await http.post(API_URL, json=body, headers=headers)
                    response.raise_for_status()
                    data: dict[str, Any] = response.json()
                    return data
                except (httpx.TransportError, httpx.HTTPStatusError, TimeoutError) as exc:
                    if attempt >= _ATTEMPTS or not _retryable(exc):
                        raise
                attempt += 1
                await asyncio.sleep(RETRY_DELAY_SECONDS)


def _retryable(exc: Exception) -> bool:
    import httpx

    if isinstance(exc, httpx.HTTPStatusError):
        status = exc.response.status_code
        return status in _RETRY_STATUSES or status >= 500
    return not isinstance(exc, TimeoutError | httpx.TimeoutException)
