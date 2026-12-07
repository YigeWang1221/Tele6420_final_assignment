"""GET /items - the endpoint required by the capstone spec.

Returns a JSON list of item names from the ``items`` table, e.g.
["Laptop", "Keyboard", ...]. Nginx exposes it publicly as /api/items.
"""
from __future__ import annotations

from flask import Blueprint, current_app, jsonify
from sqlalchemy.exc import SQLAlchemyError

from ..extensions import db
from ..models import Item
from ..responses import error

bp = Blueprint("items", __name__)


@bp.get("/items")
def get_items():
    try:
        names = db.session.execute(db.select(Item.name).order_by(Item.id)).scalars().all()
        return jsonify(names)
    except SQLAlchemyError:
        db.session.rollback()
        current_app.logger.exception("failed to read items")
        return error(503, "database unavailable")
