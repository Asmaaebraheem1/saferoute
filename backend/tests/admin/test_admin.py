"""Admin panel: auth, CSRF, pages, writes and the single-active-model rule."""

from __future__ import annotations

import pytest


def test_login_page_is_public(client):
    assert client.get("/admin/login").status_code == 200


def test_admin_pages_require_login(client):
    response = client.get("/admin/")
    assert response.status_code == 302
    assert "/admin/login" in response.headers["Location"]


def test_wrong_password_is_rejected(client):
    response = client.post(
        "/admin/login", data={"email": "admin@saferoute.app", "password": "wrong"}
    )
    assert response.status_code == 401


def test_driver_cannot_use_the_admin(client):
    response = client.post(
        "/admin/login", data={"email": "driver@saferoute.app", "password": "Driver12345"}
    )
    assert response.status_code == 401


@pytest.mark.parametrize(
    "path",
    [
        "/admin/",
        "/admin/collisions",
        "/admin/collisions/1",
        "/admin/hotspots",
        "/admin/model",
        "/admin/predictions",
        "/admin/areas",
        "/admin/areas/new",
        "/admin/areas/1/edit",
        "/admin/users",
        "/admin/audit",
        "/admin/settings",
        "/admin/seed",
    ],
)
def test_every_page_renders(admin_client, path):
    response = admin_client.get(path)
    assert response.status_code == 200
    assert b"SafeRoute" in response.data


def test_collision_filters(admin_client):
    response = admin_client.get("/admin/collisions?severity=fatal&year=2025")
    assert response.status_code == 200
    assert b"fatal" in response.data


def test_collision_detail_missing_redirects(admin_client):
    response = admin_client.get("/admin/collisions/999999")
    assert response.status_code == 302


def test_areas_crud(admin_client):
    created = admin_client.post(
        "/admin/areas/save",
        data={
            "code": "test-district",
            "name_en": "Test District",
            "name_ar": "منطقة اختبار",
            "region_en": "London",
            "region_ar": "لندن",
            "lat": "51.51",
            "lng": "-0.11",
            "population_band": "small",
        },
    )
    assert created.status_code == 302
    from app.core.extensions import db
    from app.modules.areas.models import Area

    with admin_client.application.app_context():
        area = Area.query.filter_by(code="test-district").first()
        assert area is not None
        area_id = area.id
    assert admin_client.post(f"/admin/areas/{area_id}/toggle").status_code == 302
    with admin_client.application.app_context():
        assert db.session.get(Area, area_id).is_active is False


def test_user_toggle_and_self_guard(admin_client):
    from app.core.extensions import db
    from app.modules.auth.models import User

    with admin_client.application.app_context():
        admin = User.query.filter_by(role="admin").first()
        driver = User.query.filter_by(email="lucy@saferoute.app").first()
        admin_id, driver_id = admin.id, driver.id
        was_active = driver.is_active

    assert admin_client.post(f"/admin/users/{driver_id}/toggle").status_code == 302
    with admin_client.application.app_context():
        assert db.session.get(User, driver_id).is_active is not was_active
    admin_client.post(f"/admin/users/{driver_id}/toggle")

    admin_client.post(f"/admin/users/{admin_id}/toggle")
    with admin_client.application.app_context():
        assert db.session.get(User, admin_id).is_active is True


def test_settings_save(admin_client):
    response = admin_client.post(
        "/admin/settings",
        data={
            "default_locale": "ar",
            "demo_city": "Manchester",
            "ai_enabled": "false",
            "predict_rate_limit_per_hour": "90",
            "ai_rate_limit_per_hour": "15",
            "ai_daily_token_budget": "150000",
        },
    )
    assert response.status_code == 302
    from app.core.extensions import db
    from app.modules.admin.models import Setting

    with admin_client.application.app_context():
        assert db.session.get(Setting, "demo_city").value_json == "Manchester"
        assert db.session.get(Setting, "ai_enabled").value_json is False


def test_model_activation_keeps_one_active(admin_client):
    from app.core.extensions import db
    from app.modules.admin.models import ModelVersion

    with admin_client.application.app_context():
        versions = ModelVersion.query.order_by(ModelVersion.id).all()
        target = versions[0]
        target_id = target.id
    assert (
        admin_client.post("/admin/model/activate", data={"version_id": target_id}).status_code
        == 302
    )
    with admin_client.application.app_context():
        assert ModelVersion.query.filter_by(is_active=True).count() == 1
        assert db.session.get(ModelVersion, target_id).is_active is True


def test_seed_reset_needs_confirmation(admin_client):
    response = admin_client.post("/admin/seed", data={"action": "reset", "confirm": "nope"})
    assert response.status_code == 302
    from app.modules.auth.models import User

    with admin_client.application.app_context():
        assert User.query.count() >= 4


def test_hotspot_rebuild_endpoint(admin_client):
    response = admin_client.post("/admin/hotspots/rebuild")
    assert response.status_code == 302
    from app.modules.hotspots.models import Hotspot

    with admin_client.application.app_context():
        assert Hotspot.query.count() > 0


def test_model_reload_endpoint(admin_client):
    assert admin_client.post("/admin/model/reload").status_code == 302


def test_logout_clears_session(admin_client):
    assert admin_client.post("/admin/logout").status_code == 302
    assert admin_client.get("/admin/").status_code == 302


def test_csrf_is_enforced_when_enabled(app):
    with app.test_client() as csrf_client:
        csrf_client.application.config["WTF_CSRF_ENABLED"] = True
        try:
            response = csrf_client.post(
                "/admin/login", data={"email": "admin@saferoute.app", "password": "Admin12345"}
            )
            assert response.status_code == 400
        finally:
            csrf_client.application.config["WTF_CSRF_ENABLED"] = False
