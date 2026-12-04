"""ai_usage table - token accounting without storing prompts."""

from __future__ import annotations

from app.core.db import utcnow
from app.core.extensions import db


class AiUsage(db.Model):
    __tablename__ = "ai_usage"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    purpose = db.Column(db.Text, nullable=False, default="explanation", index=True)
    prompt_hash = db.Column(db.Text, nullable=False)
    model = db.Column(db.Text, nullable=False, default="openrouter/free")
    prompt_tokens = db.Column(db.Integer, nullable=True)
    completion_tokens = db.Column(db.Integer, nullable=True)
    latency_ms = db.Column(db.Integer, nullable=True)
    status = db.Column(db.Text, nullable=False, default="ok")
    error_code = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow, index=True)
