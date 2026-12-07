"""Response helpers (port of utils/MyRequestEntity.java)."""
from __future__ import annotations

from flask import Response, jsonify

NO_CACHE_HEADERS = {
    "Cache-Control": "no-cache, no-store, must-revalidate",
    "Pragma": "no-cache",
    "X-Content-Type-Options": "nosniff",
}


def error(status: int, message: str):
    # Same body shape as the Java app: {"error message": "..."}
    return jsonify({"error message": message}), status


def status_only(status: int) -> Response:
    return Response(status=status)
