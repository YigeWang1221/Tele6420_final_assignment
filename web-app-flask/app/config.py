"""Configuration loaded from environment variables.

On EC2 the variables come from /etc/web-app-flask/app.env, which the Ansible
``app`` role renders from SSM Parameter Store values and systemd loads through
``EnvironmentFile=``. Locally you can export them yourself or set DATABASE_URL.
"""
from __future__ import annotations

import os

from sqlalchemy.engine import URL


def _database_uri() -> str:
    explicit = os.environ.get("DATABASE_URL")
    if explicit:
        return explicit

    missing = [k for k in ("DB_HOST", "DB_USER", "DB_PASSWORD") if not os.environ.get(k)]
    if missing:
        raise RuntimeError(
            "Database is not configured. Set DATABASE_URL, or set "
            + ", ".join(missing)
            + " (see web-app-flask/.env.example)."
        )

    # URL.create escapes special characters in the password for us.
    url = URL.create(
        drivername="mysql+pymysql",
        username=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        host=os.environ["DB_HOST"],
        port=int(os.environ.get("DB_PORT", "3306")),
        database=os.environ.get("DB_NAME", "capstone"),
    )
    return url.render_as_string(hide_password=False)


def load_config() -> dict:
    uri = _database_uri()
    engine_options: dict = {"pool_pre_ping": True}
    if uri.startswith("mysql"):
        # RDS closes idle connections; recycle before that and fail fast on connect.
        engine_options.update(pool_recycle=280, connect_args={"connect_timeout": 5})

    return {
        "SQLALCHEMY_DATABASE_URI": uri,
        "SQLALCHEMY_ENGINE_OPTIONS": engine_options,
        "SQLALCHEMY_TRACK_MODIFICATIONS": False,
        "BCRYPT_ROUNDS": int(os.environ.get("BCRYPT_ROUNDS", "12")),
        "LOG_LEVEL": os.environ.get("LOG_LEVEL", "INFO"),
        "SEED_ITEMS": [
            s.strip()
            for s in os.environ.get(
                "SEED_ITEMS", "Laptop,Keyboard,Mouse,Monitor,Headphones,Webcam"
            ).split(",")
            if s.strip()
        ],
    }
