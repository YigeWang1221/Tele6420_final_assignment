"""Request validation (port of the Bean Validation rules on the Java DTOs)."""
from __future__ import annotations

import re
from typing import Any, List, Optional

NAME_RE = re.compile(r"^[A-Za-z\s]{1,20}$")
EMAIL_RE = re.compile(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")

PRODUCT_TEXT_FIELDS = {"name": 255, "description": 255, "sku": 50, "manufacturer": 255}


def parse_id(raw: str) -> Optional[int]:
    """Return a positive int id, or None if the path segment is not one."""
    return int(raw) if raw.isdigit() and int(raw) > 0 else None


def validate_user(data: dict) -> List[str]:
    """CreateUserDto rules: names letters/spaces 1-20, password 8-50, username an email 5-50."""
    errors = []
    for field in ("first_name", "last_name"):
        value = data.get(field)
        if not isinstance(value, str) or not NAME_RE.match(value) or not value.strip():
            errors.append(f"{field} must be 1-20 letters or spaces")
    password = data.get("password")
    if not isinstance(password, str) or not 8 <= len(password) <= 50:
        errors.append("password must be 8-50 characters")
    username = data.get("username")
    if not isinstance(username, str) or not 5 <= len(username) <= 50 or not EMAIL_RE.match(username):
        errors.append("username must be a valid email address (5-50 characters)")
    return errors


def _validate_quantity(value: Any) -> Optional[str]:
    # bool is a subclass of int in Python; reject it explicitly.
    if isinstance(value, bool) or not isinstance(value, int):
        return "quantity must be an integer"
    if not 0 <= value <= 100:
        return "quantity must be between 0 and 100"
    return None


def validate_product(data: dict, partial: bool = False) -> List[str]:
    """Full validation for POST/PUT; with partial=True only the fields present (PATCH)."""
    errors = []
    for field, max_len in PRODUCT_TEXT_FIELDS.items():
        if field not in data:
            if not partial:
                errors.append(f"{field} is required")
            continue
        value = data[field]
        if not isinstance(value, str) or not value.strip():
            errors.append(f"{field} must be a non-empty string")
        elif len(value) > max_len:
            errors.append(f"{field} must be at most {max_len} characters")
    if "quantity" in data:
        msg = _validate_quantity(data["quantity"])
        if msg:
            errors.append(msg)
    elif not partial:
        errors.append("quantity is required")
    return errors
