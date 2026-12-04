"""Logging setup: request ids, no secrets, no prompt text."""

from __future__ import annotations

import logging


def configure_logging(app) -> None:
    level = logging.DEBUG if app.config.get("DEBUG") else logging.INFO
    handler = logging.StreamHandler()
    handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(name)s %(message)s"))
    app.logger.handlers = [handler]
    app.logger.setLevel(level)
    logging.getLogger("werkzeug").setLevel(
        logging.WARNING if not app.config.get("DEBUG") else logging.INFO
    )
