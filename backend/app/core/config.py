"""Configuration from environment / .env with documented defaults."""

from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv

APP_VERSION = "1.0.0"

BASE_DIR = Path(__file__).resolve().parents[2]  # backend/
load_dotenv(BASE_DIR / ".env")


def env_bool(name: str, default: bool = False) -> bool:
    raw = os.environ.get(name)
    if raw is None or raw == "":
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


def env_int(name: str, default: int) -> int:
    raw = os.environ.get(name)
    try:
        return int(raw) if raw not in (None, "") else default
    except ValueError:
        return default


def sqlite_uri(raw: str) -> str:
    """Resolve a relative sqlite path against backend/ and refuse other databases."""
    if not raw or not raw.startswith("sqlite:"):
        raise RuntimeError(
            f"DATABASE_URL must start with 'sqlite:' - got {raw!r}. "
            "The stack allows SQLite only."
        )
    prefix = "sqlite:///"
    if raw.startswith(prefix):
        path = Path(raw[len(prefix) :])
        if not path.is_absolute():
            path = (BASE_DIR / path).resolve()
        path.parent.mkdir(parents=True, exist_ok=True)
        return f"sqlite:///{path}"
    return raw


class BaseConfig:
    SECRET_KEY = os.environ.get("SECRET_KEY", "dev-session-secret-change-me-0000000001")
    JWT_SECRET_KEY = os.environ.get("JWT_SECRET_KEY", "dev-jwt-secret-change-me-000000000002")
    JWT_ACCESS_TOKEN_EXPIRES = env_int("JWT_ACCESS_MINUTES", 30) * 60
    JWT_REFRESH_TOKEN_EXPIRES = env_int("JWT_REFRESH_DAYS", 30) * 86400

    SQLALCHEMY_DATABASE_URI = os.environ.get("DATABASE_URL", "sqlite:///instance/saferoute.sqlite3")
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SQLALCHEMY_ENGINE_OPTIONS = {"future": True}

    HOST = os.environ.get("HOST", "127.0.0.1")
    PORT = env_int("PORT", 5000)
    DEFAULT_LANGUAGE = os.environ.get("DEFAULT_LANGUAGE", "ar")

    OPENROUTER_API_KEY = os.environ.get("OPENROUTER_API_KEY", "")
    OPENROUTER_MODEL = os.environ.get("OPENROUTER_MODEL", "openrouter/free")
    OPENROUTER_BASE_URL = os.environ.get("OPENROUTER_BASE_URL", "https://openrouter.ai/api/v1")
    AI_ENABLED = env_bool("AI_ENABLED", True)
    AI_DAILY_TOKEN_BUDGET = env_int("AI_DAILY_TOKEN_BUDGET", 200_000)
    AI_RATE_LIMIT_PER_HOUR = env_int("AI_RATE_LIMIT_PER_HOUR", 20)
    AI_TIMEOUT_SECONDS = env_int("AI_TIMEOUT_SECONDS", 20)
    AI_COMPLETION_FLOOR_TOKENS = env_int("AI_COMPLETION_FLOOR_TOKENS", 4096)
    AI_REASONING_MAX_TOKENS = env_int("AI_REASONING_MAX_TOKENS", 1024)

    PREDICT_RATE_LIMIT_PER_HOUR = env_int("PREDICT_RATE_LIMIT_PER_HOUR", 60)
    LOGIN_RATE_LIMIT_PER_MINUTE = env_int("LOGIN_RATE_LIMIT_PER_MINUTE", 10)

    MODEL_DIR = os.environ.get("MODEL_DIR", "models")
    MODEL_ARTIFACT = os.environ.get("MODEL_ARTIFACT", "severity_ksi.json")
    MODEL_FALLBACK_ENABLED = env_bool("MODEL_FALLBACK_ENABLED", True)
    MODEL_LOAD_ON_BOOT = env_bool("MODEL_LOAD_ON_BOOT", True)
    HOTSPOTS_FILE = os.environ.get("HOTSPOTS_FILE", "data/hotspots.geojson")

    # Live weather for `weather_conditions` / `road_surface_conditions` /
    # `light_conditions` when the client does not send them. Open-Meteo needs no API key.
    WEATHER_LOOKUP_ENABLED = env_bool("WEATHER_LOOKUP_ENABLED", True)
    WEATHER_TIMEOUT_SECONDS = env_int("WEATHER_TIMEOUT_SECONDS", 3)
    WEATHER_CACHE_SECONDS = env_int("WEATHER_CACHE_SECONDS", 900)

    UPLOAD_FOLDER = os.environ.get("UPLOAD_FOLDER", "app/static/uploads")
    MAX_CONTENT_LENGTH = env_int("MAX_CONTENT_LENGTH", 30 * 1024 * 1024)

    ADMIN_SEED_EMAIL = os.environ.get("ADMIN_SEED_EMAIL", "admin@saferoute.app")
    ADMIN_SEED_PASSWORD = os.environ.get("ADMIN_SEED_PASSWORD", "Admin12345")
    DEMO_USER_PASSWORD = os.environ.get("DEMO_USER_PASSWORD", "Driver12345")
    SEED_RANDOM_SEED = env_int("SEED_RANDOM_SEED", 20261203)

    WTF_CSRF_TIME_LIMIT = None


class DevelopmentConfig(BaseConfig):
    DEBUG = True


class TestingConfig(BaseConfig):
    TESTING = True
    DEBUG = False
    SECRET_KEY = "testing-session-key-000000000000001"
    JWT_SECRET_KEY = "testing-jwt-key-0000000000000002"
    SQLALCHEMY_DATABASE_URI = "sqlite:///:memory:"
    OPENROUTER_API_KEY = ""
    AI_ENABLED = False
    # Never reach for the network in tests; the lookup is covered with a stub instead.
    WEATHER_LOOKUP_ENABLED = False
    PREDICT_RATE_LIMIT_PER_HOUR = 10_000
    LOGIN_RATE_LIMIT_PER_MINUTE = 10_000
    AI_RATE_LIMIT_PER_HOUR = 10_000
    WTF_CSRF_ENABLED = False
    SEED_RANDOM_SEED = 424242


class ProductionConfig(BaseConfig):
    DEBUG = False


CONFIGS = {
    "development": DevelopmentConfig,
    "testing": TestingConfig,
    "production": ProductionConfig,
}
