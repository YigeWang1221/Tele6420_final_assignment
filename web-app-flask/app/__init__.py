"""web-app-flask: Flask rewrite of the CSYE6225 Spring Boot webapp for the TELE6420 capstone."""
from __future__ import annotations

import logging
import socket
import time

import click
from flask import Flask, g, request
from sqlalchemy.exc import IntegrityError, OperationalError

from .config import load_config
from .extensions import db
from .models import Item
from .responses import NO_CACHE_HEADERS, error, status_only
from .routes import BLUEPRINTS

HOSTNAME = socket.gethostname()


def create_app(overrides: dict | None = None) -> Flask:
    app = Flask(__name__)
    if overrides and "SQLALCHEMY_DATABASE_URI" in overrides:
        # Tests supply their own database; skip reading DB_* variables.
        app.config.update(
            SQLALCHEMY_TRACK_MODIFICATIONS=False, BCRYPT_ROUNDS=4, LOG_LEVEL="WARNING",
            SEED_ITEMS=["Laptop", "Keyboard", "Mouse", "Monitor", "Headphones"],
        )
    else:
        app.config.update(load_config())
    if overrides:
        app.config.update(overrides)

    logging.basicConfig(
        level=app.config["LOG_LEVEL"],
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    db.init_app(app)
    for bp in BLUEPRINTS:
        app.register_blueprint(bp)

    _register_hooks(app)
    _register_error_handlers(app)
    _register_cli(app)
    return app


def _register_hooks(app: Flask) -> None:
    @app.before_request
    def start_timer_and_block_methods():
        g.start = time.perf_counter()
        # Same rule as RequestMethodFilter.java: HEAD and OPTIONS are not allowed.
        if request.method in ("HEAD", "OPTIONS"):
            return status_only(405)
        return None

    @app.after_request
    def add_headers_and_log(response):
        response.headers.update(NO_CACHE_HEADERS)
        # Shows which ASG instance answered; handy when demonstrating load balancing.
        response.headers["X-Served-By"] = HOSTNAME
        duration_ms = (time.perf_counter() - g.get("start", time.perf_counter())) * 1000
        app.logger.info(
            "method=%s path=%s status=%s duration_ms=%.2f",
            request.method, request.path, response.status_code, duration_ms,
        )
        return response


def _register_error_handlers(app: Flask) -> None:
    @app.errorhandler(404)
    def not_found(_e):
        return error(404, "not found")

    @app.errorhandler(405)
    def method_not_allowed(_e):
        return status_only(405)

    @app.errorhandler(500)
    def internal_error(_e):
        db.session.rollback()
        return error(500, "internal server error")


def _register_cli(app: Flask) -> None:
    @app.cli.command("init-db")
    @click.option("--retries", default=5, show_default=True, help="Attempts while RDS is still starting.")
    def init_db(retries: int) -> None:
        """Create all tables and preload the items table. Safe to run repeatedly."""
        for attempt in range(1, retries + 1):
            try:
                db.create_all()
                break
            except OperationalError as exc:
                # Another instance may be creating the same tables, or RDS is not ready yet.
                if attempt == retries:
                    raise
                click.echo(f"init-db attempt {attempt} failed ({exc.orig}); retrying in 5s")
                db.session.rollback()
                time.sleep(5)

        inserted = 0
        for name in app.config["SEED_ITEMS"]:
            if db.session.execute(db.select(Item.id).filter_by(name=name)).first():
                continue
            try:
                db.session.add(Item(name=name))
                db.session.commit()
                inserted += 1
            except IntegrityError:
                # Inserted concurrently by another ASG instance: that's fine.
                db.session.rollback()
        total = db.session.query(Item).count()
        click.echo(f"init-db: tables ready, inserted {inserted} item(s), {total} total")
