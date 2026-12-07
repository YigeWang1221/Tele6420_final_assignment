"""GET /healthz (port of HealthCheckController.java).

Used as the internal ALB target-group health check. Writes one row to
health_check so a broken database connection marks the instance unhealthy.
"""
from __future__ import annotations

from flask import Blueprint, current_app, request
from sqlalchemy.exc import SQLAlchemyError

from ..extensions import db
from ..models import HealthCheck
from ..responses import status_only

bp = Blueprint("health", __name__)


@bp.get("/healthz")
def healthz():
    if request.args or request.get_data():
        return status_only(400)
    try:
        db.session.add(HealthCheck())
        db.session.commit()
        return status_only(200)
    except SQLAlchemyError:
        db.session.rollback()
        current_app.logger.exception("health check failed: database unavailable")
        return status_only(503)
