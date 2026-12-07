"""User endpoints (port of UserController.java).

POST /v1/user            public    create account                 201 / 400
GET  /v1/user/<id>       Basic     read own account               200 / 400 / 401 / 403
PUT  /v1/user/<id>       Basic     update names + password        204 / 400 / 401 / 403

The S3 image upload and SNS e-mail verification flows from CSYE6225 are not
ported: they are outside the capstone scope.
"""
from __future__ import annotations

from flask import Blueprint, g, jsonify, request

from ..auth import hash_password, require_auth
from ..extensions import db
from ..models import User
from ..responses import error, status_only
from ..validators import parse_id, validate_user

bp = Blueprint("users", __name__, url_prefix="/v1/user")


def _json_body():
    data = request.get_json(silent=True)
    return data if isinstance(data, dict) else None


@bp.post("")
def create_user():
    data = _json_body()
    if data is None:
        return error(400, "request body must be a JSON object")
    problems = validate_user(data)
    if problems:
        return error(400, ", ".join(problems))
    if User.query.filter_by(username=data["username"]).first() is not None:
        return error(400, "username not unique")

    user = User(
        first_name=data["first_name"],
        last_name=data["last_name"],
        username=data["username"],
        password=hash_password(data["password"]),
    )
    db.session.add(user)
    db.session.commit()
    return jsonify(user.to_dict()), 201


def _own_user_id(raw_id: str):
    """Return (user_id, None) or (None, error_response)."""
    user_id = parse_id(raw_id)
    if user_id is None:
        return None, error(400, "wrong id format")
    if user_id != g.current_user.id:
        return None, error(403, "wrong id not permitted")
    return user_id, None


@bp.get("/<raw_id>")
@require_auth
def get_user(raw_id: str):
    _, err = _own_user_id(raw_id)
    if err:
        return err
    return jsonify(g.current_user.to_dict())


@bp.put("/<raw_id>")
@require_auth
def update_user(raw_id: str):
    _, err = _own_user_id(raw_id)
    if err:
        return err
    data = _json_body()
    if data is None:
        return error(400, "request body must be a JSON object")
    problems = validate_user(data)
    if problems:
        return error(400, ", ".join(problems))

    user = g.current_user
    if data["username"] != user.username:
        return error(400, "not allowed to update username")
    user.first_name = data["first_name"]
    user.last_name = data["last_name"]
    user.password = hash_password(data["password"])
    db.session.commit()
    return status_only(204)
