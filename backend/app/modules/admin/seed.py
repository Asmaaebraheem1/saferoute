"""Deterministic demo seed. Same seed -> same rows, every time.

Real STATS19 CSVs are never committed; `ml/` can ingest them, but the demo runs on
this reproducible generator so screenshots and tests stay stable.
"""

from __future__ import annotations

import random
from datetime import datetime, timedelta, timezone

from app.core.config import BASE_DIR
from app.core.db import utcnow
from app.core.extensions import db
from app.core.security import hash_password
from app.modules.admin.models import AdminAudit, ModelVersion, Setting
from app.modules.ai.models import AiUsage
from app.modules.alerts.models import Alert
from app.modules.areas.models import Area
from app.modules.auth.models import DriverProfile, RefreshToken, User
from app.modules.collisions.models import Casualty, Collision, Vehicle
from app.modules.hotspots import services as hotspot_services
from app.modules.hotspots.grid import cell_id_for
from app.modules.hotspots.models import Hotspot
from app.modules.predict.models import Prediction
from app.modules.reports.models import Report
from app.modules.saved.models import SavedPlace
from app.modules.trips.models import Trip, TripRoute

AREAS = [
    ("london-camden", "Camden", "كامدن", "London", "لندن", 51.5390, -0.1426, "large"),
    ("london-westminster", "Westminster", "وستمنستر", "London", "لندن", 51.4975, -0.1357, "large"),
    ("london-hackney", "Hackney", "هاكني", "London", "لندن", 51.5450, -0.0553, "large"),
    ("london-southwark", "Southwark", "ساوثوورك", "London", "لندن", 51.5035, -0.0900, "large"),
    (
        "london-tower-hamlets",
        "Tower Hamlets",
        "تاور هامليتس",
        "London",
        "لندن",
        51.5150,
        -0.0170,
        "large",
    ),
    (
        "manchester-centre",
        "Manchester Centre",
        "وسط مانشستر",
        "Manchester",
        "مانشستر",
        53.4808,
        -2.2426,
        "large",
    ),
    (
        "manchester-salford",
        "Salford",
        "سالفورد",
        "Manchester",
        "مانشستر",
        53.4875,
        -2.2901,
        "medium",
    ),
    (
        "manchester-wythenshawe",
        "Wythenshawe",
        "ويثنشو",
        "Manchester",
        "مانشستر",
        53.3800,
        -2.2700,
        "medium",
    ),
    (
        "birmingham-centre",
        "Birmingham Centre",
        "وسط بيرمنغهام",
        "Birmingham",
        "بيرمنغهام",
        52.4862,
        -1.8904,
        "large",
    ),
    ("birmingham-aston", "Aston", "أستون", "Birmingham", "بيرمنغهام", 52.5060, -1.8850, "medium"),
    (
        "birmingham-selly-oak",
        "Selly Oak",
        "سيلي أوك",
        "Birmingham",
        "بيرمنغهام",
        52.4390,
        -1.9390,
        "medium",
    ),
    (
        "birmingham-erdington",
        "Erdington",
        "إردنغتون",
        "Birmingham",
        "بيرمنغهام",
        52.5230,
        -1.8380,
        "small",
    ),
]

ROAD_TYPES = ["single_carriageway", "dual_carriageway", "roundabout", "one_way", "slip_road"]
JUNCTIONS = ["not_at_junction", "roundabout", "t_junction", "crossroads", "private_drive"]
LIGHTS = ["daylight", "dark_lit", "dark_unlit", "dark_unknown"]
WEATHER = ["fine", "rain", "snow", "fog", "wind", "other"]
SURFACE = ["dry", "wet", "snow", "flood", "other"]
VEHICLES = ["car", "car", "car", "motorcycle", "hgv", "bus", "bicycle", "pedestrian"]
AGE_BANDS = ["16-24", "25-34", "35-44", "45-54", "55-64", "65+"]
MODES = ["car", "motorcycle", "bicycle", "walking"]
DRIVERS = [
    ("driver@saferoute.app", "Sara Al-Harbi", "ar"),
    ("ahmed@saferoute.app", "Ahmed Nassar", "ar"),
    ("lucy@saferoute.app", "Lucy Bennett", "en"),
]

TABLES_IN_RESET_ORDER = [
    Prediction,
    TripRoute,
    Trip,
    SavedPlace,
    Alert,
    Report,
    AiUsage,
    AdminAudit,
    ModelVersion,
    Hotspot,
    Casualty,
    Vehicle,
    Collision,
    DriverProfile,
    RefreshToken,
    User,
    Area,
    Setting,
]


def seed_info() -> dict:
    counts = {}
    for model in (User, Area, Collision, Hotspot, Prediction, Trip, Alert, SavedPlace):
        counts[model.__tablename__] = int(db.session.query(model).count())
    return counts


def wipe() -> None:
    for model in TABLES_IN_RESET_ORDER:
        db.session.query(model).delete()
    db.session.commit()


def run(reset: bool = False) -> dict:
    from flask import current_app

    if reset:
        wipe()
    elif db.session.query(User).count():
        return {"skipped": True, "reason": "database already seeded (use --reset)"}

    started = utcnow()
    rng = random.Random(current_app.config["SEED_RANDOM_SEED"])

    areas = _seed_areas()
    users = _seed_users(areas)
    collisions = _seed_collisions(areas, rng)
    hotspot_services.rebuild()
    try:
        hotspot_services.export_geojson(BASE_DIR / "data" / "hotspots.geojson")
    except OSError:  # pragma: no cover - read-only checkout
        pass
    _seed_model_versions()
    _seed_predictions(users, areas, rng)
    _seed_trips(users, areas, rng)
    _seed_saved_places(users, areas, rng)
    _seed_alerts(users, rng)
    _seed_settings(current_app.config)

    return {
        "skipped": False,
        "collisions": len(collisions),
        "areas": len(areas),
        "users": len(users),
        "seconds": round((utcnow() - started).total_seconds(), 2),
    }


def _seed_areas() -> list[Area]:
    rows = []
    for code, name_en, name_ar, region_en, region_ar, lat, lng, band in AREAS:
        area = Area(
            code=code,
            name_en=name_en,
            name_ar=name_ar,
            region_en=region_en,
            region_ar=region_ar,
            lat=lat,
            lng=lng,
            population_band=band,
        )
        db.session.add(area)
        rows.append(area)
    db.session.commit()
    return rows


def _seed_users(areas: list[Area]) -> list[User]:
    from flask import current_app

    admin = User(
        email=current_app.config["ADMIN_SEED_EMAIL"],
        password_hash=hash_password(current_app.config["ADMIN_SEED_PASSWORD"]),
        display_name="SafeRoute Admin",
        role="admin",
        locale="en",
    )
    admin.profile = DriverProfile(transport_mode="car", age_band="35-44", home_area_id=areas[0].id)
    db.session.add(admin)

    users = [admin]
    password = current_app.config["DEMO_USER_PASSWORD"]
    for index, (email, name, locale) in enumerate(DRIVERS):
        user = User(
            email=email,
            password_hash=hash_password(password),
            display_name=name,
            role="driver",
            locale=locale,
        )
        user.profile = DriverProfile(
            transport_mode=MODES[index % len(MODES)],
            age_band=AGE_BANDS[(index + 1) % len(AGE_BANDS)],
            home_area_id=areas[index % len(areas)].id,
        )
        db.session.add(user)
        users.append(user)
    db.session.commit()
    return users


def _nearest_area(areas: list[Area], lat: float, lng: float) -> Area:
    return min(areas, key=lambda a: (a.lat - lat) ** 2 + (a.lng - lng) ** 2)


def _seed_collisions(areas: list[Area], rng: random.Random) -> list[Collision]:
    collisions: list[Collision] = []
    start = datetime(2021, 1, 1, tzinfo=timezone.utc)
    total_days = 5 * 365
    for index in range(2000):
        area = rng.choice(areas)
        lat = round(area.lat + rng.gauss(0, 0.012), 6)
        lng = round(area.lng + rng.gauss(0, 0.016), 6)
        if index < 60:
            # keep the newest weeks populated so the weekly report is never empty
            occurred = utcnow() - timedelta(
                days=rng.randint(0, 20),
                hours=rng.randint(0, 12),
                minutes=rng.randint(0, 59),
            )
        else:
            occurred = start + timedelta(
                days=rng.randint(0, total_days - 1),
                hours=rng.choice([7, 8, 9, 12, 15, 17, 18, 19, 22, 23, 2]),
                minutes=rng.randint(0, 59),
            )
        hour = occurred.hour
        light = "daylight" if 7 <= hour <= 17 else rng.choice(LIGHTS[1:])
        weather = rng.choices(WEATHER, weights=[62, 20, 4, 5, 5, 4])[0]
        surface = "dry" if weather == "fine" else rng.choices(SURFACE, weights=[25, 55, 8, 4, 8])[0]
        road_type = rng.choices(ROAD_TYPES, weights=[55, 20, 10, 10, 5])[0]
        junction = rng.choices(JUNCTIONS, weights=[55, 8, 22, 10, 5])[0]
        speed = rng.choices([20, 30, 40, 50, 60, 70], weights=[12, 48, 16, 12, 8, 4])[0]
        mode = rng.choices(["car", "motorcycle", "bicycle", "pedestrian"], weights=[70, 10, 8, 12])[
            0
        ]

        risk = 0.10
        risk += 0.06 if light != "daylight" else 0
        risk += 0.05 if weather in {"rain", "snow", "fog"} else 0
        risk += 0.04 if surface in {"wet", "snow", "flood"} else 0
        risk += 0.05 if speed >= 50 else 0
        risk += 0.05 if mode in {"motorcycle", "bicycle", "pedestrian"} else 0
        risk += 0.03 if junction in {"t_junction", "crossroads"} else 0
        roll = rng.random()

        if roll < risk * 0.12:
            severity = "fatal"
        elif roll < risk + 0.16:
            severity = "serious"
        else:
            severity = "slight"

        collision = Collision(
            source_ref=f"seed-{index + 1:05d}",
            occurred_at=occurred,
            year=occurred.year,
            month=occurred.month,
            day_of_week=occurred.isoweekday(),
            hour=hour,
            latitude=lat,
            longitude=lng,
            severity=severity,
            ksi=severity in {"serious", "fatal"},
            speed_limit=speed,
            road_type=road_type,
            junction_detail=junction,
            light_conditions=light,
            weather_conditions=weather,
            road_surface_conditions=surface,
            urban_or_rural=rng.choice(["urban", "urban", "urban", "rural"]),
            number_of_vehicles=rng.randint(1, 3),
            number_of_casualties=0,
            area_id=area.id,
            cell_id=cell_id_for(lat, lng),
        )
        db.session.add(collision)
        collisions.append(collision)

    db.session.flush()

    for collision in collisions:
        vehicle_count = collision.number_of_vehicles
        casualty_count = rng.choices([0, 1, 2, 3], weights=[35, 45, 15, 5])[0]
        if collision.severity != "slight" and casualty_count == 0:
            casualty_count = 1
        collision.number_of_casualties = casualty_count

        for _ in range(vehicle_count):
            db.session.add(
                Vehicle(
                    collision_id=collision.id,
                    vehicle_type=rng.choice(VEHICLES),
                    driver_age_band=rng.choice(AGE_BANDS),
                    driver_sex=rng.choice(["m", "f", "unknown"]),
                    manoeuvre=rng.choice(
                        ["going_ahead", "turning_left", "turning_right", "slowing", "overtaking"]
                    ),
                )
            )
        for _ in range(casualty_count):
            db.session.add(
                Casualty(
                    collision_id=collision.id,
                    casualty_class=rng.choice(["driver", "passenger", "pedestrian", "cyclist"]),
                    casualty_type=rng.choice(
                        ["car_occupant", "pedestrian", "cyclist", "motorcyclist"]
                    ),
                    age_band=rng.choice(AGE_BANDS),
                    sex=rng.choice(["m", "f", "unknown"]),
                    injury_severity=collision.severity,
                )
            )
    db.session.commit()
    return collisions


def _seed_model_versions() -> list[ModelVersion]:
    from app.modules.predict.engine import MODEL

    artifact = BASE_DIR / "models" / "severity_ksi.json"
    checksum = MODEL.status().get("checksum") or "0" * 64
    versions = [
        ("2026.10.1", 0.50, {"recall": 0.61, "precision": 0.38, "f1": 0.47, "pr_auc": 0.42}),
        ("2026.11.1", 0.40, {"recall": 0.68, "precision": 0.35, "f1": 0.46, "pr_auc": 0.45}),
        ("2026.12.1", 0.34, {"recall": 0.74, "precision": 0.33, "f1": 0.46, "pr_auc": 0.48}),
    ]
    rows = []
    for _, (version, threshold, metrics) in enumerate(versions):
        row = ModelVersion(
            version=version,
            years_json={"train": [2021, 2024], "test": [2025]},
            threshold=threshold,
            metrics_json={
                **metrics,
                "note": "seed placeholder - retrain with ml/train_severity.py",
            },
            features_json=[],
            artifact_path="models/severity_ksi.json",
            checksum=checksum,
            is_active=bool(artifact.exists() and version == "2026.12.1"),
            notes="seeded registry row" if not artifact.exists() else "active artifact",
        )
        db.session.add(row)
        rows.append(row)
    db.session.commit()
    return rows


def _seed_predictions(users: list[User], areas: list[Area], rng: random.Random) -> None:
    from app.modules.predict.engine import MODEL

    for _ in range(25):
        user = rng.choice(users)
        area = rng.choice(areas)
        payload = {
            "lat": round(area.lat + rng.gauss(0, 0.01), 6),
            "lng": round(area.lng + rng.gauss(0, 0.01), 6),
            "area_id": area.id,
            "hour": rng.randint(0, 23),
            "day_of_week": rng.randint(1, 7),
            "transport_mode": rng.choice(MODES),
            "age_band": rng.choice(AGE_BANDS),
            "light_conditions": rng.choice(LIGHTS),
            "weather_conditions": rng.choice(WEATHER),
            "road_surface_conditions": rng.choice(SURFACE),
            "speed_limit": rng.choice([20, 30, 40, 50, 60, 70]),
            "road_type": rng.choice(ROAD_TYPES),
            "junction_detail": rng.choice(JUNCTIONS),
        }
        scoring = {k: v for k, v in payload.items() if k not in {"lat", "lng", "area_id"}}
        result = MODEL.score(scoring) if MODEL.is_loaded else MODEL.fallback_score(scoring)
        db.session.add(
            Prediction(
                user_id=user.id,
                area_id=area.id,
                input_json=payload,
                ksi_probability=result["ksi_probability"],
                risk_score=result["risk_score"],
                risk_band=result["risk_band"],
                top_factors_json=result["factors"],
                model_version=result["model_version"],
                source=result["source"],
            )
        )
    db.session.commit()


def _seed_trips(users: list[User], areas: list[Area], rng: random.Random) -> None:
    from app.modules.trips.planner import plan

    drivers = [user for user in users if user.role == "driver"]
    for index in range(8):
        user = drivers[index % len(drivers)]
        origin_area = rng.choice(areas)
        dest_area = rng.choice([area for area in areas if area.id != origin_area.id])
        result = plan(
            {"lat": origin_area.lat, "lng": origin_area.lng, "area_id": origin_area.id},
            {"lat": dest_area.lat, "lng": dest_area.lng, "area_id": dest_area.id},
            MODES[index % len(MODES)],
        )
        best = result["routes"][0]
        status = ["planned", "active", "completed", "completed"][index % 4]
        trip = Trip(
            user_id=user.id,
            status=status,
            transport_mode=result["transport_mode"],
            origin_area_id=origin_area.id,
            dest_area_id=dest_area.id,
            distance_km=best["distance_km"],
            risk_score=best["risk_score"],
            risk_band=best["risk_band"],
            hotspots_passed=len(best["hotspots"]),
            alerts_count=rng.randint(0, 2),
            started_at=(
                utcnow() - timedelta(days=index) if status in {"active", "completed"} else None
            ),
            ended_at=utcnow() - timedelta(days=index, hours=-1) if status == "completed" else None,
        )
        db.session.add(trip)
        db.session.flush()
        for route in result["routes"]:
            db.session.add(
                TripRoute(
                    trip_id=trip.id,
                    label=route["label"],
                    risk_score=route["risk_score"],
                    risk_band=route["risk_band"],
                    duration_min=route["duration_min"],
                    distance_km=route["distance_km"],
                    geometry_geojson=route["geometry"],
                    hotspots_json=route["hotspots"],
                )
            )
    db.session.commit()


def _seed_saved_places(users: list[User], areas: list[Area], rng: random.Random) -> None:
    labels = [("Home", "المنزل"), ("Work", "العمل"), ("Gym", "النادي"), ("Family", "العائلة")]
    for user in [u for u in users if u.role == "driver"]:
        for label_en, label_ar in labels[:2]:
            area = rng.choice(areas)
            db.session.add(
                SavedPlace(
                    user_id=user.id,
                    label=label_ar if user.locale == "ar" else label_en,
                    area_id=area.id,
                    lat=area.lat,
                    lng=area.lng,
                )
            )
    db.session.commit()


def _seed_alerts(users: list[User], rng: random.Random) -> None:
    drivers = [user for user in users if user.role == "driver"]
    templates = [
        (
            "weather",
            "Heavy rain warning",
            "تحذير من أمطار غزيرة",
            "Wet roads in your saved area - allow extra braking distance.",
            "طرق مبللة في منطقتك المحفوظة - اترك مسافة توقف أكبر.",
        ),
        (
            "hotspot",
            "New hotspot near you",
            "نقطة خطورة جديدة قريبة منك",
            "A cell near your home crossed the danger band this week.",
            "تجاوزت خلية قريبة من منزلك حد الخطورة هذا الأسبوع.",
        ),
        (
            "trip",
            "Trip completed",
            "اكتملت الرحلة",
            "Your last trip stayed on the safer corridor for 82% of the distance.",
            "بقيت رحلتك الأخيرة على الممر الأكثر أماناً لمسافة 82%.",
        ),
        (
            "system",
            "Weekly report ready",
            "التقرير الأسبوعي جاهز",
            "Your weekly risk digest is ready in the reports tab.",
            "ملخص المخاطر الأسبوعي جاهز في تبويب التقارير.",
        ),
    ]
    for index in range(6):
        user = drivers[index % len(drivers)]
        kind, title_en, title_ar, body_en, body_ar = templates[index % len(templates)]
        db.session.add(
            Alert(
                user_id=user.id,
                kind=kind,
                title_en=title_en,
                title_ar=title_ar,
                body_en=body_en,
                body_ar=body_ar,
                is_read=index % 3 == 0,
            )
        )
    db.session.commit()


def _seed_settings(config) -> None:
    values = {
        "default_locale": config.get("DEFAULT_LANGUAGE", "ar"),
        "demo_city": "London",
        "ai_enabled": bool(config.get("AI_ENABLED", True)),
        "predict_rate_limit_per_hour": config.get("PREDICT_RATE_LIMIT_PER_HOUR", 60),
        "ai_rate_limit_per_hour": config.get("AI_RATE_LIMIT_PER_HOUR", 20),
        "ai_daily_token_budget": config.get("AI_DAILY_TOKEN_BUDGET", 200000),
        "hotspots_last_built_at": utcnow().isoformat(),
    }
    for key, value in values.items():
        db.session.merge(Setting(key=key, value_json=value))
    db.session.commit()
