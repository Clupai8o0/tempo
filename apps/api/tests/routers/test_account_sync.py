"""Sync and deletion are account/device plumbing, with no MCP training siblings."""

from __future__ import annotations

from collections.abc import AsyncIterator
from typing import Any
from urllib.parse import parse_qs, urlsplit

import pytest
from app.api import deps
from app.core.config import get_settings
from app.main import create_app
from app.models import (
    AiCall,
    Exercise,
    ExerciseSet,
    OAuthAuthorizationCode,
    OAuthRefreshToken,
    PersonalRecord,
    PersonalRecordHistory,
    PlannedSet,
    Skill,
    SkillProgress,
    User,
    UserSync,
    WorkoutSession,
)
from app.services import oauth, sets, users
from httpx import ASGITransport, AsyncClient
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from tests._authhelp import bearer, extract_approval, mint_access_token, pkce_pair, session_cookies
from tests._factories import (
    make_custom_exercise,
    make_global_exercise,
    make_planned_set,
    make_session,
    make_user,
)
from tests.services.test_sync import move, workout


async def test_a_change_is_saved_before_the_phone_hears_ok(db_session: AsyncSession) -> None:
    # A phone forgets what it was told is safe, so a save that fails afterwards would lose it.
    user = await make_user(db_session)
    order: list[str] = []

    async def saving() -> AsyncIterator[AsyncSession]:
        yield db_session
        order.append("saved")

    application = create_app()
    application.dependency_overrides[deps.get_db] = saving

    async def watched(scope: Any, receive: Any, send: Any) -> None:
        async def note(message: Any) -> None:
            order.append(message["type"])
            await send(message)

        await application(scope, receive, note)

    async with AsyncClient(
        transport=ASGITransport(app=watched), base_url="http://testserver"
    ) as client:
        _, tokens = await mint_access_token(db_session, user_id=user.id, client_id="tempo-ios")
        for request in (
            client.post("/api/sync", json={}, headers=bearer(tokens.access_token)),
            client.post(
                "/oauth/token",
                data={
                    "grant_type": "refresh_token",
                    "refresh_token": tokens.refresh_token,
                    "client_id": "tempo-ios",
                },
            ),
        ):
            order.clear()
            assert (await request).status_code == 200
            assert order[:2] == ["saved", "http.response.start"] and order.count("saved") == 1


@pytest.mark.parametrize("scope,method", [("workouts.read", "post"), ("workouts.write", "get")])
async def test_sync_scope_boundary(
    unauth_client: AsyncClient, db_session: AsyncSession, scope: str, method: str
) -> None:
    user = await make_user(db_session)
    _, tokens = await mint_access_token(db_session, user_id=user.id, scope=scope)
    response = await unauth_client.request(
        method,
        "/api/sync",
        headers=bearer(tokens.access_token),
        **({"json": {}} if method == "post" else {}),
    )
    assert response.status_code == 403


@pytest.mark.parametrize(
    "field,value",
    [
        ("weight_kg", -1),
        ("weight_kg", "NaN"),
        ("weight_kg", "Infinity"),
        ("rpe", 11),
        ("rpe", 0),
        ("entered_unit", "stone"),
        ("reps", -1),
        ("hold_seconds", 2147483648),
        ("notes", "bad\x00value"),
        ("notes", "n" * 100_001),
        ("done_at", 999999999999999999),
        ("seq", -1),
        ("set_number", 0),
    ],
)
async def test_invalid_set_is_422(app_client: AsyncClient, field: str, value: Any) -> None:
    payload = workout().model_dump(mode="json")
    payload["sets"][0][field] = value
    response = await app_client.post("/api/sync", json={"workouts": [payload]})
    assert response.status_code == 422, response.text


@pytest.mark.parametrize(
    "field,value",
    [
        ("name", "n" * 5_001),
        ("name", "bad\x00value"),
        ("cues", ["x"] * 1_001),
        ("cues", ["x" * 100_001]),
        ("cues", ["bad\x00cue"]),
        ("muscle", "Unknown"),
        ("base_kg", "NaN"),
    ],
)
async def test_invalid_move_is_422(app_client: AsyncClient, field: str, value: Any) -> None:
    payload = move().model_dump(mode="json")
    payload[field] = value
    response = await app_client.post("/api/sync", json={"moves": [payload]})
    assert response.status_code == 422, response.text


@pytest.mark.parametrize(
    "field,value",
    [
        ("started_at", -3_000_000_000_000),
        ("ended_at", 0),
        ("local_hour", 24),
        ("source", "unknown"),
        ("title", "x" * 5_001),
        ("time_zone", "bad\x00zone"),
    ],
)
async def test_invalid_session_is_422(app_client: AsyncClient, field: str, value: Any) -> None:
    payload = workout().model_dump(mode="json")
    payload["session"][field] = value
    response = await app_client.post("/api/sync", json={"workouts": [payload]})
    assert response.status_code == 422, response.text


async def test_batch_bounds_duplicate_ids_and_bad_cursors(app_client: AsyncClient) -> None:
    own = move().model_dump(mode="json")
    for body in (
        {"moves": [own] * 201},
        {"moves": [own] * 2},
        {"workouts": [workout(count=21).model_dump(mode="json") for _ in range(100)]},
        {"workouts": [workout().model_dump(mode="json") for _ in range(101)]},
    ):
        assert (await app_client.post("/api/sync", json=body)).status_code == 422
    for query in ("after=-1", "limit=0", "limit=101", "after=9223372036854775808"):
        assert (await app_client.get(f"/api/sync?{query}")).status_code == 422


async def test_ios_full_code_flow_and_revoke(
    unauth_client: AsyncClient, db_session: AsyncSession, caplog: pytest.LogCaptureFixture
) -> None:
    user = await make_user(db_session)
    redirect = "com.clupai.tempo:/oauth/callback"
    bad_registration = await unauth_client.post(
        "/oauth/register", json={"redirect_uris": [redirect]}
    )
    assert bad_registration.status_code == 400
    metadata = (await unauth_client.get("/.well-known/oauth-authorization-server")).json()
    assert metadata["revocation_endpoint"].endswith("/oauth/revoke")
    verifier, challenge = pkce_pair()
    params = {
        "response_type": "code",
        "client_id": "tempo-ios",
        "redirect_uri": redirect,
        "scope": "workouts.read workouts.write",
        "state": "ios-state",
        "code_challenge": challenge,
        "code_challenge_method": "S256",
        "resource": get_settings().mcp_resource,
    }
    for _ in range(2):
        consent = await unauth_client.get(
            "/oauth/authorize", params=params, cookies=session_cookies(user.id)
        )
        assert consent.status_code == 200 and "Tempo for iPhone" in consent.text
    approved = await unauth_client.post(
        "/oauth/authorize/consent",
        data={"approval": extract_approval(consent.text), "decision": "approve"},
        cookies=session_cookies(user.id),
    )
    target = urlsplit(approved.headers["location"])
    assert target.scheme == "com.clupai.tempo" and target.path == "/oauth/callback"
    query = parse_qs(target.query)
    assert query["state"] == ["ios-state"]
    response = await unauth_client.post(
        "/oauth/token",
        data={
            "grant_type": "authorization_code",
            "code": query["code"][0],
            "client_id": "tempo-ios",
            "redirect_uri": redirect,
            "code_verifier": verifier,
            "resource": get_settings().mcp_resource,
        },
    )
    assert response.status_code == 200, response.text
    tokens = response.json()
    headers = bearer(tokens["access_token"])
    assert (await unauth_client.get("/api/sync", headers=headers)).status_code == 200
    assert (await unauth_client.post("/api/sync", json={}, headers=headers)).status_code == 200
    rotated = (
        await unauth_client.post(
            "/oauth/token",
            data={
                "grant_type": "refresh_token",
                "refresh_token": tokens["refresh_token"],
                "client_id": "tempo-ios",
            },
        )
    ).json()
    # Another client cannot revoke this grant, and unknown tokens are equally successful.
    for token, client_id in ((tokens["refresh_token"], "wrong-client"), ("unknown", "tempo-ios")):
        assert (
            await unauth_client.post("/oauth/revoke", data={"token": token, "client_id": client_id})
        ).status_code == 200
    assert (await unauth_client.get("/api/me", headers=headers)).status_code == 200
    assert (
        await unauth_client.post(
            "/oauth/revoke", data={"token": tokens["refresh_token"], "client_id": "tempo-ios"}
        )
    ).status_code == 200
    assert (
        await unauth_client.get("/api/me", headers=bearer(rotated["access_token"]))
    ).status_code == 401
    assert (
        await unauth_client.post(
            "/oauth/token",
            data={
                "grant_type": "refresh_token",
                "refresh_token": rotated["refresh_token"],
                "client_id": "tempo-ios",
            },
        )
    ).status_code == 400
    assert (await unauth_client.post("/oauth/revoke", data={})).status_code == 400
    assert all(
        secret not in caplog.text
        for secret in (tokens["refresh_token"], tokens["access_token"], rotated["refresh_token"])
    )


async def test_a_cookie_that_outlived_its_account_signs_in_again(
    unauth_client: AsyncClient, db_session: AsyncSession
) -> None:
    user = await make_user(db_session)
    cookies = session_cookies(user.id)
    params = {
        "response_type": "code",
        "client_id": "tempo-ios",
        "redirect_uri": "com.clupai.tempo:/oauth/callback",
        "scope": "workouts.read workouts.write",
        "state": "s",
        "code_challenge": pkce_pair()[1],
        "code_challenge_method": "S256",
        "resource": get_settings().mcp_resource,
    }
    consent = await unauth_client.get("/oauth/authorize", params=params, cookies=cookies)
    assert consent.status_code == 200
    await users.delete_account(db_session, user.id)
    again = await unauth_client.get("/oauth/authorize", params=params, cookies=cookies)
    assert again.status_code == 302 and "/oauth/login/google" in again.headers["location"]
    approved = await unauth_client.post(
        "/oauth/authorize/consent",
        data={"approval": extract_approval(consent.text), "decision": "approve"},
        cookies=cookies,
    )
    assert approved.status_code == 401


async def test_a_read_only_phone_sign_in_cannot_delete_the_account(
    unauth_client: AsyncClient, db_session: AsyncSession
) -> None:
    user = await make_user(db_session)
    _, tokens = await mint_access_token(
        db_session, user_id=user.id, scope="workouts.read", client_id="tempo-ios"
    )
    refused = await unauth_client.delete("/api/me", headers=bearer(tokens.access_token))
    assert refused.status_code == 403
    assert await users.exists(db_session, user.id)


async def test_renewing_after_the_account_is_gone_is_a_plain_refusal(
    db_session: AsyncSession, monkeypatch: pytest.MonkeyPatch
) -> None:
    user = await make_user(db_session)
    user_id = user.id
    _, tokens = await mint_access_token(db_session, user_id=user_id, client_id="tempo-ios")
    lock = oauth.lock_refresh_chain

    async def deleted_while_waiting(db: AsyncSession, chain_id: Any) -> None:
        await lock(db, chain_id)
        await users.delete_account(db, user_id)

    monkeypatch.setattr(oauth, "lock_refresh_chain", deleted_while_waiting)
    with pytest.raises(oauth.OAuthError) as refused:
        await oauth.refresh_access_token(
            db_session, refresh_token=tokens.refresh_token, client_id="tempo-ios"
        )
    assert refused.value.error == "invalid_grant"


@pytest.mark.parametrize("via", ["session", "tempo-ios"])
async def test_delete_account_with_all_dependents(
    unauth_client: AsyncClient, db_session: AsyncSession, via: str
) -> None:
    user = await make_user(db_session)
    other = await make_user(db_session, email="other@example.com")
    global_ex = await make_global_exercise(db_session)
    own = await make_custom_exercise(db_session, user_id=user.id, name="Mine", slug="mine")
    training = await make_session(db_session, user_id=user.id)
    await sets.log_set(
        db_session,
        user_id=user.id,
        session_id=training.id,
        exercise_id=own.id,
        set_number=1,
        weight_kg=80,
        reps=5,
    )
    await make_planned_set(db_session, user_id=user.id, session_id=training.id, exercise_id=own.id)
    other_session = await make_session(db_session, user_id=other.id)
    skill_id = (await db_session.execute(select(Skill.id).limit(1))).scalar_one()
    db_session.add(SkillProgress(user_id=user.id, skill_id=skill_id))
    db_session.add(AiCall(user_id=user.id, kind="machine"))
    await db_session.flush()
    chat_client, chat_tokens = await mint_access_token(db_session, user_id=user.id)
    denied = await unauth_client.delete("/api/me", headers=bearer(chat_tokens.access_token))
    assert denied.status_code == 403
    assert (
        await db_session.execute(select(User.id).where(User.id == user.id))
    ).scalar_one() == user.id
    ios_tokens = await oauth._issue_token_pair(
        db_session,
        user_id=user.id,
        client_id="tempo-ios",
        scope="workouts.read workouts.write",
        resource=get_settings().mcp_resource,
    )
    if via == "session":
        kwargs: dict[str, Any] = {
            "cookies": session_cookies(user.id),
            "headers": {"X-Tempo-Client": "web"},
        }
    else:
        kwargs = {"headers": bearer(ios_tokens.access_token)}
    user_id, own_id, other_id, other_session_id = user.id, own.id, other.id, other_session.id
    response = await unauth_client.delete("/api/me", **kwargs)
    assert response.status_code == 204, response.text
    assert (
        "tempo_session=" in response.headers["set-cookie"]
        and "Max-Age=0" in response.headers["set-cookie"]
    )
    for model in (
        WorkoutSession,
        ExerciseSet,
        PlannedSet,
        PersonalRecord,
        PersonalRecordHistory,
        SkillProgress,
        AiCall,
        OAuthAuthorizationCode,
        OAuthRefreshToken,
        UserSync,
    ):
        assert (
            await db_session.execute(
                select(func.count()).select_from(model).where(model.user_id == user_id)
            )
        ).scalar_one() == 0
    assert (
        await db_session.execute(select(Exercise.id).where(Exercise.id == own_id))
    ).scalar_one_or_none() is None
    assert (
        await db_session.execute(select(Exercise.id).where(Exercise.id == global_ex.id))
    ).scalar_one() == global_ex.id
    assert (
        await db_session.execute(
            select(WorkoutSession.id).where(WorkoutSession.id == other_session_id)
        )
    ).scalar_one() == other_session_id
    assert (
        await db_session.execute(select(User.id).where(User.id == other_id))
    ).scalar_one() == other_id
    for token in (ios_tokens.access_token, chat_tokens.access_token):
        assert (await unauth_client.get("/api/me", headers=bearer(token))).status_code == 401
    assert (
        await unauth_client.post(
            "/api/sync",
            json={},
            cookies=session_cookies(user_id),
            headers={"X-Tempo-Client": "web"},
        )
    ).status_code == 401
