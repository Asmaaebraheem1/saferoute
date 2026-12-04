"""SafeRoute smoke test - stdlib only, no tokens printed.

Usage (server already running):
    python scripts\smoke.py
    set BASE_URL=http://10.0.2.2:5000/api/v1 && python scripts\smoke.py
    set SMOKE_EMAIL=... && set SMOKE_PASSWORD=... && python scripts\smoke.py
    set REQUIRE_MODEL=1 && python scripts\smoke.py     (fail when the artifact is missing)

Exit code 0 = everything answered as documented, 1 = at least one check failed.
"""

from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request

BASE_URL = os.environ.get("BASE_URL", "http://127.0.0.1:5000/api/v1").rstrip("/")
EMAIL = os.environ.get("SMOKE_EMAIL", "driver@saferoute.app")
PASSWORD = os.environ.get("SMOKE_PASSWORD", "Driver12345")
REQUIRE_MODEL = os.environ.get("REQUIRE_MODEL", "0") in {"1", "true", "yes"}
TIMEOUT = float(os.environ.get("SMOKE_TIMEOUT", "10"))

results: list[tuple[str, bool, str]] = []


def call(method: str, path: str, body: dict | None = None, token: str | None = None):
    url = f"{BASE_URL}{path}"
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(url, data=data, method=method)
    request.add_header("Content-Type", "application/json")
    if token:
        request.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            raw = response.read().decode()
            return response.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as error:
        raw = error.read().decode()
        try:
            return error.code, json.loads(raw) if raw else None
        except json.JSONDecodeError:
            return error.code, None
    except (urllib.error.URLError, TimeoutError) as error:
        return 0, {"error": str(error)}


def check(name: str, ok: bool, detail: str = "") -> None:
    results.append((name, ok, detail))
    print(f"{'PASS' if ok else 'FAIL'}  {name}{(' - ' + detail) if detail else ''}")


def main() -> int:
    status, body = call("GET", "/health")
    check("health 200", status == 200, f"status {status}")
    model = (body or {}).get("data", {}).get("model", {})
    check("database ok", (body or {}).get("data", {}).get("db") == "ok")
    if REQUIRE_MODEL:
        check("model artifact loaded", bool(model.get("loaded")), str(model.get("error") or ""))
    else:
        print(f"INFO  model loaded={model.get('loaded')} version={model.get('version')}")

    status, body = call("GET", "/meta")
    check("meta 200", status == 200, f"status {status}")

    status, body = call("GET", "/areas?per_page=3")
    areas = (body or {}).get("data") or []
    check("areas seeded", status == 200 and len(areas) > 0, f"{len(areas)} areas")

    status, body = call("GET", "/hotspots?limit=5")
    features = ((body or {}).get("data") or {}).get("features") or []
    check("hotspots geojson", status == 200 and len(features) > 0, f"{len(features)} features")

    payload = {
        "lat": 51.5074,
        "lng": -0.1278,
        "hour": 23,
        "day_of_week": 5,
        "transport_mode": "motorcycle",
        "light_conditions": "dark_unlit",
        "weather_conditions": "rain",
        "road_surface_conditions": "wet",
        "speed_limit": 60,
        "road_type": "single_carriageway",
        "junction_detail": "t_junction",
    }
    status, body = call("POST", "/predict", payload)
    data = (body or {}).get("data") or {}
    check("predict 200", status == 200, f"status {status}")
    check(
        "predict has probability + band",
        isinstance(data.get("ksi_probability"), (int, float)) and data.get("risk_band") in {"safe", "caution", "danger"},
        f"{data.get('risk_band')} {data.get('ksi_probability')}",
    )

    status, body = call("GET", "/predict/best-time?lat=51.5074&lng=-0.1278&date=2026-12-05")
    hours = ((body or {}).get("data") or {}).get("hours") or []
    check("best-time has 24 hours", status == 200 and len(hours) == 24, f"{len(hours)} hours")

    status, body = call("POST", "/ai/explain", {"payload": payload, "locale": "ar"})
    text = ((body or {}).get("data") or {}).get("text") or ""
    check("ai/explain never 500", status == 200 and bool(text), f"status {status}")

    status, body = call("POST", "/auth/login", {"email": EMAIL, "password": PASSWORD})
    tokens = (body or {}).get("data") or {}
    check("login", status == 200 and bool(tokens.get("access_token")), f"status {status}")
    access = tokens.get("access_token")

    if access:
        status, body = call("GET", "/auth/me", token=access)
        check("/auth/me", status == 200, f"status {status}")
        status, body = call("GET", "/predict/history?per_page=5", token=access)
        check("/predict/history", status == 200, f"status {status}")
        status, body = call("POST", "/trips/plan", {
            "origin": {"lat": 51.5074, "lng": -0.1278, "area_id": 1},
            "destination": {"lat": 51.5194, "lng": -0.1020, "area_id": 4},
            "transport_mode": "car",
        }, token=access)
        routes = ((body or {}).get("data") or {}).get("routes") or []
        check("trips/plan routes", status == 200 and len(routes) == 2, f"{len(routes)} routes")
        status, body = call("GET", "/alerts", token=access)
        check("/alerts", status == 200, f"status {status}")
        status, body = call("GET", "/reports/weekly", token=access)
        check("/reports/weekly", status == 200, f"status {status}")

    status, _ = call("GET", "/nope")
    check("unknown route 404", status == 404, f"status {status}")

    failed = [name for name, ok, _detail in results if not ok]
    print()
    if failed:
        print(f"SMOKE FAILED - {len(failed)} of {len(results)} checks: {', '.join(failed)}")
        return 1
    print(f"SMOKE OK - {len(results)} checks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
