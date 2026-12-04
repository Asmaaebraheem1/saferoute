"""Cookie-session auth for the Jinja admin (CSRF handled globally)."""

from __future__ import annotations

from functools import wraps

from flask import flash, redirect, request, session, url_for

from app.core.extensions import db
from app.core.security import verify_password
from app.modules.auth.models import User

SESSION_KEY = "admin_user_id"


def current_admin() -> User | None:
    user_id = session.get(SESSION_KEY)
    if not user_id:
        return None
    user = db.session.get(User, int(user_id))
    if not user or not user.is_active or user.role != "admin":
        session.pop(SESSION_KEY, None)
        return None
    return user


def login(email: str, password: str) -> User | None:
    user = User.query.filter_by(email=email.strip().lower()).first()
    if not user or user.role != "admin" or not user.is_active:
        return None
    if not verify_password(password, user.password_hash):
        return None
    session.clear()
    session[SESSION_KEY] = user.id
    session.permanent = False
    return user


def logout() -> None:
    session.pop(SESSION_KEY, None)


def admin_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if current_admin() is None:
            flash("Sign in to continue", "error")
            return redirect(url_for("admin.login_view", next=request.path))
        return view(*args, **kwargs)

    return wrapped
