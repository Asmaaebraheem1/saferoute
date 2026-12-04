"""Register every JSON API blueprint (flask-openapi3) and exempt them from CSRF.

The app talks JWT over /api/v1; the cookie+CSRF session is only for /admin.
"""

from __future__ import annotations

BLUEPRINT_MODULES = [
    ("app.modules.system.routes", "bp"),
    ("app.modules.auth.routes", "bp"),
    ("app.modules.areas.routes", "bp"),
    ("app.modules.hotspots.routes", "bp"),
    ("app.modules.predict.routes", "bp"),
    ("app.modules.trips.routes", "bp"),
    ("app.modules.saved.routes", "bp"),
    ("app.modules.alerts.routes", "bp"),
    ("app.modules.alerts.routes", "sos_bp"),
    ("app.modules.reports.routes", "bp"),
    ("app.modules.ai.routes", "bp"),
]


def register_api(app, csrf) -> None:
    import importlib

    for module_path, attribute in BLUEPRINT_MODULES:
        module = importlib.import_module(module_path)
        blueprint = getattr(module, attribute)
        csrf.exempt(blueprint)
        app.register_api(blueprint)
