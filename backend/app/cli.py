"""Flask CLI: seed, hotspot rebuild, model registry."""

from __future__ import annotations

import json

import click
from flask import current_app

from app.core.extensions import db


def register_cli(app) -> None:
    @app.cli.command("seed")
    @click.option("--reset", is_flag=True, help="Delete everything first")
    def seed_command(reset: bool) -> None:
        """Create the deterministic demo database."""
        from app.modules.admin import seed as seed_module

        result = seed_module.run(reset=reset)
        click.echo(json.dumps(result, indent=2))

    @app.cli.command("seed-info")
    def seed_info_command() -> None:
        """Row counts for every seeded table."""
        from app.modules.admin import seed as seed_module

        click.echo(json.dumps(seed_module.seed_info(), indent=2))

    @app.cli.command("hotspots-rebuild")
    @click.option("--export/--no-export", default=True, help="Rewrite data/hotspots.geojson")
    def hotspots_rebuild(export: bool) -> None:
        """Recompute hotspot cells from the collisions table."""
        from app.core.config import BASE_DIR
        from app.modules.hotspots import services as hotspot_services

        result = hotspot_services.rebuild()
        if export:
            path = hotspot_services.export_geojson(BASE_DIR / "data" / "hotspots.geojson")
            result["geojson"] = str(path)
        click.echo(json.dumps(result, indent=2))

    @app.cli.command("model-reload")
    def model_reload() -> None:
        """Load the artifact from MODEL_ARTIFACT (or the active registry row)."""
        from app.modules.predict.engine import MODEL, load_model_from_config

        loaded = load_model_from_config(current_app)
        click.echo(json.dumps({**MODEL.status(), "loaded_now": loaded}, indent=2))

    @app.cli.command("model-activate")
    @click.argument("version")
    def model_activate(version: str) -> None:
        """Mark one registry row active and load its artifact."""
        from app.modules.admin.models import ModelVersion
        from app.modules.predict.engine import MODEL

        row = ModelVersion.query.filter_by(version=version).first()
        if not row:
            raise click.ClickException(f"version {version} not found")
        ModelVersion.query.filter(ModelVersion.id != row.id).update({"is_active": False})
        row.is_active = True
        db.session.commit()
        loaded = MODEL.load(row.artifact_path)
        click.echo(
            json.dumps({**MODEL.status(), "activated": version, "loaded_now": loaded}, indent=2)
        )

    @app.cli.command("whoami")
    def whoami() -> None:
        """Show the effective configuration (secrets redacted)."""
        safe = {
            key: ("set" if "KEY" in key or "SECRET" in key else value)
            for key, value in current_app.config.items()
            if key.isupper() and isinstance(value, str | int | bool | float)
        }
        click.echo(json.dumps(safe, indent=2, default=str))
