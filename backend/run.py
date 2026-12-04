"""Entry point: `python run.py` (dev server) and `flask --app run.py <command>`."""

from __future__ import annotations

from app import create_app
from app.core.extensions import db

app = create_app()


@app.shell_context_processor
def _shell_context() -> dict:
    from app import models

    return {"db": db, "models": models}


if __name__ == "__main__":
    app.run(
        host=app.config.get("HOST", "127.0.0.1"),
        port=int(app.config.get("PORT", 5000)),
        debug=bool(app.config.get("DEBUG")),
    )
