"""HTTP Basic authentication with bcrypt (port of MySecurityConf.java)."""
from __future__ import annotations

from functools import wraps

import bcrypt
from flask import current_app, g, request

from .models import User
from .responses import error


def hash_password(raw: str) -> str:
    rounds = current_app.config["BCRYPT_ROUNDS"]
    return bcrypt.hashpw(raw.encode(), bcrypt.gensalt(rounds=rounds)).decode()


def check_password(raw: str, hashed: str) -> bool:
    try:
        return bcrypt.checkpw(raw.encode(), hashed.encode())
    except ValueError:
        return False


def _unauthorized():
    body, status = error(401, "authentication required")
    body.headers["WWW-Authenticate"] = 'Basic realm="web-app-flask"'
    return body, status


def require_auth(view):
    """Resolve the Basic-auth user into ``g.current_user`` or return 401."""

    @wraps(view)
    def wrapper(*args, **kwargs):
        creds = request.authorization
        if creds is None or creds.type != "basic" or not creds.username:
            return _unauthorized()
        user = User.query.filter_by(username=creds.username).first()
        if user is None or not check_password(creds.password or "", user.password):
            return _unauthorized()
        g.current_user = user
        return view(*args, **kwargs)

    return wrapper
