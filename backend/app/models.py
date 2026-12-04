"""Single import point for Alembic and tests.

Every table lives in its module; this file only re-exports the classes so
`flask db migrate` sees one metadata with no duplicate table definitions.
"""

from __future__ import annotations

from app.modules.admin.models import AdminAudit, ModelVersion, Setting
from app.modules.ai.models import AiUsage
from app.modules.alerts.models import Alert
from app.modules.areas.models import Area
from app.modules.auth.models import DriverProfile, RefreshToken, User
from app.modules.collisions.models import Casualty, Collision, Vehicle
from app.modules.hotspots.models import Hotspot
from app.modules.predict.models import Prediction
from app.modules.reports.models import Report
from app.modules.saved.models import SavedPlace
from app.modules.trips.models import Trip, TripRoute

__all__ = [
    "AdminAudit",
    "AiUsage",
    "Alert",
    "Area",
    "Casualty",
    "Collision",
    "DriverProfile",
    "Hotspot",
    "ModelVersion",
    "Prediction",
    "RefreshToken",
    "Report",
    "SavedPlace",
    "Setting",
    "Trip",
    "TripRoute",
    "User",
    "Vehicle",
]
