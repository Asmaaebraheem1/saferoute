"""Rebuild the hotspot layer from the backend database (convenience wrapper).

The canonical implementation lives in `backend/app/modules/hotspots/services.py` so the app,
the admin button and this script can never disagree:

    python ml/build_hotspots.py            # rebuild rows + data/hotspots.geojson
    python ml/build_hotspots.py --export-only

Requires the backend's own dependencies only (no pandas/numpy).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1] / "backend"
sys.path.insert(0, str(BACKEND))


def main() -> None:
    parser = argparse.ArgumentParser(description="Rebuild hotspot cells from collisions")
    parser.add_argument("--export-only", action="store_true", help="rewrite the GeoJSON, keep the rows")
    args = parser.parse_args()

    from app import create_app
    from app.modules.hotspots import services

    app = create_app()
    with app.app_context():
        if args.export_only:
            path = services.export_geojson(BACKEND / "data" / "hotspots.geojson")
            print(json.dumps({"geojson": str(path)}, indent=2))
            return
        result = services.rebuild()
        path = services.export_geojson(BACKEND / "data" / "hotspots.geojson")
        result["geojson"] = str(path)
        print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
