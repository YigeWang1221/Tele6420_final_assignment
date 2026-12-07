"""Database models (ported from the CSYE6225 Spring Boot JPA entities).

Tables:
  items         - required by the capstone spec (DB capstone, column name VARCHAR(255))
  health_check  - one row per /healthz call, same as the Java app
  users         - accounts with bcrypt-hashed passwords
  product       - products owned by a user
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import BigInteger, Integer

from .extensions import db

# BIGINT on MySQL, INTEGER on SQLite (SQLite only auto-increments INTEGER PKs).
BigIntPK = BigInteger().with_variant(Integer(), "sqlite")


def utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def iso(dt: datetime | None) -> str | None:
    return None if dt is None else dt.replace(microsecond=0).isoformat() + "Z"


class Item(db.Model):
    __tablename__ = "items"

    id = db.Column(Integer, primary_key=True, autoincrement=True)
    name = db.Column(db.String(255), nullable=False, unique=True)


class HealthCheck(db.Model):
    __tablename__ = "health_check"

    check_id = db.Column(BigIntPK, primary_key=True, autoincrement=True)
    check_datetime = db.Column(db.DateTime, nullable=False, default=utcnow)


class User(db.Model):
    __tablename__ = "users"

    id = db.Column(BigIntPK, primary_key=True, autoincrement=True)
    first_name = db.Column(db.String(50), nullable=False)
    last_name = db.Column(db.String(50), nullable=False)
    password = db.Column(db.String(255), nullable=False)  # bcrypt hash, never returned
    username = db.Column(db.String(50), nullable=False, unique=True)
    account_created = db.Column(db.DateTime, nullable=False, default=utcnow)
    account_updated = db.Column(db.DateTime, nullable=False, default=utcnow, onupdate=utcnow)
    verified = db.Column(db.Boolean, nullable=False, default=False)

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "first_name": self.first_name,
            "last_name": self.last_name,
            "username": self.username,
            "account_created": iso(self.account_created),
            "account_updated": iso(self.account_updated),
            "verified": self.verified,
        }


class Product(db.Model):
    __tablename__ = "product"

    id = db.Column(BigIntPK, primary_key=True, autoincrement=True)
    name = db.Column(db.String(255), nullable=False)
    description = db.Column(db.String(255), nullable=False)
    sku = db.Column(db.String(50), nullable=False, unique=True)
    manufacturer = db.Column(db.String(255), nullable=False)
    quantity = db.Column(BigInteger, nullable=False)
    date_added = db.Column(db.DateTime, nullable=False, default=utcnow)
    date_last_updated = db.Column(db.DateTime, nullable=False, default=utcnow, onupdate=utcnow)
    owner_user_id = db.Column(BigIntPK, db.ForeignKey("users.id"), nullable=False, index=True)

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "name": self.name,
            "description": self.description,
            "sku": self.sku,
            "manufacturer": self.manufacturer,
            "quantity": self.quantity,
            "date_added": iso(self.date_added),
            "date_last_updated": iso(self.date_last_updated),
            "owner_user_id": self.owner_user_id,
        }
