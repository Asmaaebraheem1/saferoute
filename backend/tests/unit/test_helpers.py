"""Pure helpers: grid, security, planner, pagination."""

from __future__ import annotations

from app.core.pagination import MAX_PER_PAGE
from app.core.security import fingerprint, hash_password, validate_password, verify_password
from app.modules.hotspots.grid import cell_center, cell_id_for, cell_ring
from app.modules.trips.planner import haversine_km


def test_cell_id_is_stable_and_round_trips():
    first = cell_id_for(51.50735, -0.12776)
    second = cell_id_for(51.50736, -0.12777)
    assert first == second
    lat, lng = cell_center(first)
    assert abs(lat - 51.50735) < 0.01
    assert abs(lng + 0.12776) < 0.01


def test_cell_ring_is_closed():
    ring = cell_ring("51.5000:-0.1200")
    assert ring[0] == ring[-1]
    assert len(ring) == 5
    assert all(len(point) == 2 for point in ring)


def test_password_hash_and_rules():
    hashed = hash_password("secret123")
    assert hashed != "secret123"
    assert verify_password("secret123", hashed) is True
    assert verify_password("wrong", hashed) is False
    assert validate_password("short") == ["at least 8 characters", "one digit"]
    assert validate_password("secret123") == []


def test_fingerprint_is_deterministic():
    assert fingerprint("abc") == fingerprint("abc")
    assert fingerprint("abc") != fingerprint("abd")


def test_haversine_london_to_manchester():
    distance = haversine_km(51.5074, -0.1278, 53.4808, -2.2426)
    assert 255 < distance < 275


def test_per_page_cap_constant():
    assert MAX_PER_PAGE == 50
