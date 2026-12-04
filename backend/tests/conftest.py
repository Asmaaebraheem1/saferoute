"""Shared fixtures: one seeded database per test session, fresh client per test."""

from __future__ import annotations

import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


@pytest.fixture(scope="session")
def app(tmp_path_factory):
    os.environ["FLASK_ENV"] = "testing"
    from app import create_app
    from app.core.extensions import db

    db_path = tmp_path_factory.mktemp("db") / "test.sqlite3"
    application = create_app(
        "testing",
        SQLALCHEMY_DATABASE_URI=f"sqlite:///{db_path}",
        SECRET_KEY="testing-session-key-000000000000001",
        JWT_SECRET_KEY="testing-jwt-key-0000000000000002",
    )
    with application.app_context():
        db.create_all()
        from app.modules.admin import seed

        seed.run(reset=True)
        from app.modules.predict.engine import load_model_from_config

        load_model_from_config(application)
    yield application


@pytest.fixture()
def client(app):
    from app.core.rate_limit import limiter

    limiter.reset()
    with app.test_client() as test_client:
        yield test_client


@pytest.fixture()
def admin_client(app):
    with app.test_client() as test_client:
        response = test_client.post(
            "/admin/login",
            data={"email": "admin@saferoute.app", "password": "Admin12345"},
        )
        assert response.status_code == 302
        yield test_client


@pytest.fixture()
def driver_tokens(client):
    response = client.post(
        "/api/v1/auth/login",
        json={"email": "driver@saferoute.app", "password": "Driver12345"},
    )
    assert response.status_code == 200
    return response.get_json()["data"]


@pytest.fixture()
def auth(driver_tokens):
    return {"Authorization": f"Bearer {driver_tokens['access_token']}"}
