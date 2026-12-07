import base64
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app import create_app  # noqa: E402
from app.extensions import db  # noqa: E402


@pytest.fixture()
def app():
    app = create_app({"SQLALCHEMY_DATABASE_URI": "sqlite:///:memory:", "TESTING": True})
    with app.app_context():
        app.test_cli_runner().invoke(args=["init-db"])
        yield app
        db.session.remove()
        db.drop_all()


@pytest.fixture()
def client(app):
    return app.test_client()


def basic(username, password):
    token = base64.b64encode(f"{username}:{password}".encode()).decode()
    return {"Authorization": f"Basic {token}"}


USER = {
    "first_name": "Jane",
    "last_name": "Doe",
    "username": "jane@example.com",
    "password": "correct-horse",
}


@pytest.fixture()
def user(client):
    resp = client.post("/v1/user", json=USER)
    assert resp.status_code == 201
    return resp.get_json()


@pytest.fixture()
def auth():
    return basic(USER["username"], USER["password"])
