"""Product endpoints (port of ProductController.java, without the S3 image routes).

GET    /v1/product/<id>   public           200 / 400 / 404
POST   /v1/product        Basic            201 / 400 / 401
PUT    /v1/product/<id>   Basic, owner     204 / 400 / 401 / 403 / 404   (all fields)
PATCH  /v1/product/<id>   Basic, owner     204 / 400 / 401 / 403 / 404   (fields present)
DELETE /v1/product/<id>   Basic, owner     204 / 400 / 401 / 403 / 404

The SKU is unique and cannot be changed after creation.
"""
from __future__ import annotations

from flask import Blueprint, g, jsonify, request

from ..auth import require_auth
from ..extensions import db
from ..models import Product
from ..responses import error, status_only
from ..validators import PRODUCT_TEXT_FIELDS, parse_id, validate_product

bp = Blueprint("products", __name__, url_prefix="/v1/product")

UPDATABLE_FIELDS = ("name", "description", "manufacturer", "quantity")


def _json_body():
    data = request.get_json(silent=True)
    return data if isinstance(data, dict) else None


def _find_product(raw_id: str, owner_only: bool):
    """Return (product, None) or (None, error_response)."""
    product_id = parse_id(raw_id)
    if product_id is None:
        return None, error(400, "wrong id format")
    product = db.session.get(Product, product_id)
    if product is None:
        return None, error(404, "no such product")
    if owner_only and product.owner_user_id != g.current_user.id:
        return None, error(403, "user permission not allowed")
    return product, None


@bp.get("/<raw_id>")
def get_product(raw_id: str):
    product, err = _find_product(raw_id, owner_only=False)
    if err:
        return err
    return jsonify(product.to_dict())


@bp.post("")
@require_auth
def create_product():
    data = _json_body()
    if data is None:
        return error(400, "request body must be a JSON object")
    problems = validate_product(data)
    if problems:
        return error(400, ", ".join(problems))
    if Product.query.filter_by(sku=data["sku"]).first() is not None:
        return error(400, "sku not unique")

    product = Product(owner_user_id=g.current_user.id, **{f: data[f] for f in PRODUCT_TEXT_FIELDS})
    product.quantity = data["quantity"]
    db.session.add(product)
    db.session.commit()
    return jsonify(product.to_dict()), 201


def _update(raw_id: str, partial: bool):
    product, err = _find_product(raw_id, owner_only=True)
    if err:
        return err
    data = _json_body()
    if not data:
        return error(400, "request body must be a non-empty JSON object")
    problems = validate_product(data, partial=partial)
    if problems:
        return error(400, ", ".join(problems))
    if "sku" in data and data["sku"] != product.sku:
        return error(400, "sku is unchangeable")

    for field in UPDATABLE_FIELDS:
        if field in data:
            setattr(product, field, data[field])
    db.session.commit()
    return status_only(204)


@bp.put("/<raw_id>")
@require_auth
def replace_product(raw_id: str):
    return _update(raw_id, partial=False)


@bp.patch("/<raw_id>")
@require_auth
def patch_product(raw_id: str):
    return _update(raw_id, partial=True)


@bp.delete("/<raw_id>")
@require_auth
def delete_product(raw_id: str):
    product, err = _find_product(raw_id, owner_only=True)
    if err:
        return err
    db.session.delete(product)
    db.session.commit()
    return status_only(204)
