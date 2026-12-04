"""Register, login, refresh rotation, logout and profile edits."""

from __future__ import annotations


def test_register_returns_tokens_and_profile(client):
    response = client.post(
        "/api/v1/auth/register",
        json={
            "email": "new.driver@example.com",
            "password": "secret123",
            "display_name": "Noor",
            "locale": "ar",
        },
    )
    assert response.status_code == 201
    data = response.get_json()["data"]
    assert data["user"]["email"] == "new.driver@example.com"
    assert data["token_type"] == "Bearer"
    assert data["expires_in"] > 0


def test_register_duplicate_email_conflicts(client):
    payload = {"email": "twice@example.com", "password": "secret123", "display_name": "Twice"}
    assert client.post("/api/v1/auth/register", json=payload).status_code == 201
    response = client.post("/api/v1/auth/register", json=payload)
    assert response.status_code == 409
    assert response.get_json()["error"]["code"] == "conflict"


def test_register_rejects_weak_password(client):
    response = client.post(
        "/api/v1/auth/register",
        json={"email": "weak@example.com", "password": "short", "display_name": "Weak"},
    )
    assert response.status_code == 422


def test_login_wrong_password_is_401(client):
    response = client.post(
        "/api/v1/auth/login", json={"email": "driver@saferoute.app", "password": "nope"}
    )
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "invalid_credentials"


def test_refresh_rotates_and_blocks_reuse(client, driver_tokens):
    refresh = driver_tokens["refresh_token"]
    headers = {"Authorization": f"Bearer {refresh}"}
    first = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh}, headers=headers)
    assert first.status_code == 200
    assert first.get_json()["data"]["refresh_token"] != refresh
    second = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh}, headers=headers)
    assert second.status_code == 401


def test_me_requires_token(client):
    assert client.get("/api/v1/auth/me").status_code == 401


def test_me_and_patch_profile(client, auth):
    me = client.get("/api/v1/auth/me", headers=auth)
    assert me.status_code == 200
    assert me.get_json()["data"]["role"] == "driver"

    patched = client.patch(
        "/api/v1/auth/me",
        json={"display_name": "Sara Updated", "transport_mode": "bicycle", "locale": "en"},
        headers=auth,
    )
    assert patched.status_code == 200
    data = patched.get_json()["data"]
    assert data["display_name"] == "Sara Updated"
    assert data["transport_mode"] == "bicycle"


def test_logout_revokes_refresh_token(client, driver_tokens):
    headers = {"Authorization": f"Bearer {driver_tokens['access_token']}"}
    response = client.post(
        "/api/v1/auth/logout",
        json={"refresh_token": driver_tokens["refresh_token"]},
        headers=headers,
    )
    assert response.status_code == 204
    reuse = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": driver_tokens["refresh_token"]},
        headers={"Authorization": f"Bearer {driver_tokens['refresh_token']}"},
    )
    assert reuse.status_code == 401


def test_forgot_password_never_reveals_accounts(client):
    known = client.post("/api/v1/auth/forgot-password", json={"email": "driver@saferoute.app"})
    unknown = client.post("/api/v1/auth/forgot-password", json={"email": "ghost@example.com"})
    assert known.status_code == known.status_code == 204
    assert unknown.status_code == 204
