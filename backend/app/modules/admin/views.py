"""Admin panel routes (server rendered, no SPA)."""

from __future__ import annotations

from flask import Blueprint, flash, redirect, render_template, request, url_for
from sqlalchemy import desc, func, or_

from app.core.config import BASE_DIR
from app.core.extensions import db
from app.modules.admin import seed as seed_module
from app.modules.admin import services
from app.modules.admin.auth import admin_required, current_admin, login, logout
from app.modules.admin.models import ModelVersion
from app.modules.areas.models import Area
from app.modules.auth.models import User
from app.modules.collisions.models import Collision
from app.modules.hotspots.models import Hotspot
from app.modules.predict.engine import MODEL
from app.modules.predict.models import Prediction

admin_bp = Blueprint("admin", __name__, url_prefix="/admin")


def _page() -> int:
    try:
        return max(1, int(request.args.get("page", 1)))
    except ValueError:
        return 1


@admin_bp.route("/login", methods=["GET", "POST"])
def login_view():
    if current_admin():
        return redirect(url_for("admin.dashboard"))
    if request.method == "POST":
        user = login(request.form.get("email", ""), request.form.get("password", ""))
        if not user:
            flash("Wrong email or password, or the account is not an admin", "error")
            return render_template("admin/login.html"), 401
        services.audit(user.id, "login", "users", user.id)
        return redirect(request.args.get("next") or url_for("admin.dashboard"))
    return render_template("admin/login.html")


@admin_bp.post("/logout")
@admin_required
def logout_view():
    logout()
    flash("Signed out", "ok")
    return redirect(url_for("admin.login_view"))


@admin_bp.get("/")
@admin_required
def dashboard():
    return render_template("admin/dashboard.html", stats=services.dashboard(), model=MODEL.status())


@admin_bp.get("/collisions")
@admin_required
def collisions():
    page = _page()
    per_page = 25
    query = Collision.query
    year = request.args.get("year")
    area_id = request.args.get("area_id")
    severity = request.args.get("severity")
    search = (request.args.get("q") or "").strip()

    if year:
        query = query.filter(Collision.year == int(year))
    if area_id:
        query = query.filter(Collision.area_id == int(area_id))
    if severity:
        query = query.filter(Collision.severity == severity)
    if search:
        query = query.filter(
            or_(
                Collision.source_ref.ilike(f"%{search}%"),
                Collision.cell_id.ilike(f"%{search}%"),
            )
        )
    total = query.count()
    rows = (
        query.order_by(desc(Collision.occurred_at))
        .limit(per_page)
        .offset((page - 1) * per_page)
        .all()
    )
    years = [
        row[0]
        for row in db.session.query(Collision.year).distinct().order_by(Collision.year.desc())
    ]
    areas = Area.query.order_by(Area.name_en).all()
    return render_template(
        "admin/collisions.html",
        rows=rows,
        total=total,
        page=page,
        pages=(total + per_page - 1) // per_page,
        years=years,
        areas=areas,
        filters={"year": year, "area_id": area_id, "severity": severity, "q": search},
    )


@admin_bp.get("/collisions/<int:collision_id>")
@admin_required
def collision_detail(collision_id: int):
    row = db.session.get(Collision, collision_id)
    if not row:
        flash("Collision not found", "error")
        return redirect(url_for("admin.collisions"))
    same_cell = (
        Collision.query.filter_by(cell_id=row.cell_id)
        .order_by(desc(Collision.occurred_at))
        .limit(8)
        .all()
    )
    predictions = (
        Prediction.query.filter(Prediction.input_json["cell_id"].as_string() == row.cell_id)
        .order_by(desc(Prediction.requested_at))
        .limit(8)
        .all()
    )
    hotspot = (
        Hotspot.query.filter_by(cell_id=row.cell_id).order_by(desc(Hotspot.period_year)).first()
    )
    return render_template(
        "admin/collision_detail.html",
        row=row,
        same_cell=same_cell,
        predictions=predictions,
        hotspot=hotspot,
    )


@admin_bp.get("/hotspots")
@admin_required
def hotspots():
    year = request.args.get("year")
    query = Hotspot.query
    if year:
        query = query.filter(Hotspot.period_year == int(year))
    rows = query.order_by(desc(Hotspot.period_year), desc(Hotspot.risk_index)).limit(100).all()
    years = [
        row[0]
        for row in db.session.query(Hotspot.period_year)
        .distinct()
        .order_by(Hotspot.period_year.desc())
    ]
    geojson = BASE_DIR / "data" / "hotspots.geojson"
    return render_template(
        "admin/hotspots.html",
        rows=rows,
        years=years,
        year=year,
        total=Hotspot.query.count(),
        geojson_exists=geojson.exists(),
        geojson_size=round(geojson.stat().st_size / 1024, 1) if geojson.exists() else 0,
    )


@admin_bp.post("/hotspots/rebuild")
@admin_required
def rebuild_hotspots():
    result = hotspot_rebuild()
    admin = current_admin()
    services.audit(admin.id if admin else None, "create", "hotspots", None, result)
    flash(f"Rebuilt {result['cells']} cells for {len(result['years'])} years", "ok")
    return redirect(url_for("admin.hotspots"))


def hotspot_rebuild() -> dict:
    from app.modules.hotspots import services as hotspot_services

    result = hotspot_services.rebuild()
    try:
        hotspot_services.export_geojson(BASE_DIR / "data" / "hotspots.geojson")
    except OSError:  # pragma: no cover
        flash("GeoJSON export failed (read-only checkout)", "error")
    return result


@admin_bp.get("/model")
@admin_required
def model_registry():
    versions = ModelVersion.query.order_by(desc(ModelVersion.trained_at)).all()
    return render_template(
        "admin/model.html",
        versions=versions,
        status=MODEL.status(),
        meta=MODEL.artifact_meta(),
        uploads=sorted((BASE_DIR / "models").glob("*.json")),
    )


@admin_bp.post("/model/activate")
@admin_required
def model_activate():
    version_id = request.form.get("version_id", "")
    admin = current_admin()
    target = services.activate_model(int(version_id), admin.id if admin else None)
    if not target:
        flash("Version not found", "error")
    else:
        MODEL.load(target.artifact_path)
        flash(f"Activated {target.version}", "ok")
    return redirect(url_for("admin.model_registry"))


@admin_bp.post("/model/reload")
@admin_required
def model_reload():
    from flask import current_app

    from app.modules.predict.engine import load_model_from_config

    ok_flag = load_model_from_config(current_app)
    flash(
        "Artifact reloaded" if ok_flag else "No artifact found - fallback rules stay active",
        "ok" if ok_flag else "error",
    )
    return redirect(url_for("admin.model_registry"))


@admin_bp.get("/areas")
@admin_required
def areas():
    rows = Area.query.order_by(Area.region_en, Area.name_en).all()
    counts = dict(
        db.session.query(Collision.area_id, func.count(Collision.id))
        .group_by(Collision.area_id)
        .all()
    )
    return render_template("admin/areas.html", rows=rows, counts=counts)


@admin_bp.route("/areas/new", methods=["GET"])
@admin_bp.route("/areas/<int:area_id>/edit", methods=["GET"])
@admin_required
def area_form(area_id: int | None = None):
    area = db.session.get(Area, area_id) if area_id else None
    return render_template("admin/area_form.html", area=area)


@admin_bp.post("/areas/save")
@admin_required
def area_save():
    area_id = request.form.get("id")
    area = db.session.get(Area, int(area_id)) if area_id else Area()
    area.code = request.form.get("code", "").strip()
    area.name_en = request.form.get("name_en", "").strip()
    area.name_ar = request.form.get("name_ar", "").strip()
    area.region_en = request.form.get("region_en", "").strip()
    area.region_ar = request.form.get("region_ar", "").strip()
    try:
        area.lat = float(request.form.get("lat", 0))
        area.lng = float(request.form.get("lng", 0))
    except ValueError:
        flash("Latitude and longitude must be numbers", "error")
        return redirect(url_for("admin.areas"))
    area.population_band = request.form.get("population_band") or None
    if not area_id:
        db.session.add(area)
    db.session.commit()
    admin = current_admin()
    services.audit(admin.id if admin else None, "update" if area_id else "create", "areas", area.id)
    flash("Area saved", "ok")
    return redirect(url_for("admin.areas"))


@admin_bp.post("/areas/<int:area_id>/toggle")
@admin_required
def area_toggle(area_id: int):
    area = db.session.get(Area, area_id)
    if area:
        area.is_active = not area.is_active
        db.session.commit()
        admin = current_admin()
        services.audit(
            admin.id if admin else None,
            "activate" if area.is_active else "deactivate",
            "areas",
            area.id,
        )
        flash(f"{area.name_en} is now {'active' if area.is_active else 'inactive'}", "ok")
    return redirect(url_for("admin.areas"))


@admin_bp.get("/users")
@admin_required
def users():
    rows = User.query.order_by(User.created_at).all()
    return render_template("admin/users.html", rows=rows)


@admin_bp.post("/users/<int:user_id>/toggle")
@admin_required
def user_toggle(user_id: int):
    user = db.session.get(User, user_id)
    admin = current_admin()
    if user and admin and user.id == admin.id:
        flash("You cannot deactivate your own account", "error")
        return redirect(url_for("admin.users"))
    if user:
        user.is_active = not user.is_active
        db.session.commit()
        services.audit(
            admin.id if admin else None,
            "activate" if user.is_active else "deactivate",
            "users",
            user.id,
        )
        flash(f"{user.email} is now {'active' if user.is_active else 'inactive'}", "ok")
    return redirect(url_for("admin.users"))


@admin_bp.get("/predictions")
@admin_required
def predictions():
    return render_template("admin/predictions.html", rows=services.recent_predictions(50))


@admin_bp.get("/audit")
@admin_required
def audit_log():
    return render_template("admin/audit.html", rows=services.recent_audit(100))


@admin_bp.route("/settings", methods=["GET", "POST"])
@admin_required
def settings():
    if request.method == "POST":
        admin = current_admin()
        services.save_settings(request.form.to_dict(), admin.id if admin else None)
        flash("Settings saved", "ok")
        return redirect(url_for("admin.settings"))
    return render_template("admin/settings.html", values=services.get_settings())


@admin_bp.route("/seed", methods=["GET", "POST"])
@admin_required
def seed_page():
    info = seed_module.seed_info()
    if request.method == "POST":
        action = request.form.get("action", "seed")
        confirm = (request.form.get("confirm") or "").strip().upper()
        if action == "reset" and confirm != "RESET":
            flash("Type RESET to confirm a full wipe", "error")
            return redirect(url_for("admin.seed_page"))
        result = seed_module.run(reset=(action == "reset"))
        admin = current_admin()
        services.audit(admin.id if admin else None, "seed_reset", "database", None, result)
        flash(
            (
                "Database already seeded - use reset to rebuild"
                if result.get("skipped")
                else f"Seeded {result.get('collisions', 0)} collisions in {result.get('seconds')}s"
            ),
            "ok" if not result.get("skipped") else "error",
        )
        return redirect(url_for("admin.dashboard"))
    return render_template("admin/seed.html", info=info)
