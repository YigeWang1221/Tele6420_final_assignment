import pytest
from conftest import basic

PRODUCT = {
    "name": "Desk Lamp",
    "description": "LED lamp",
    "sku": "LAMP-001",
    "manufacturer": "Acme",
    "quantity": 10,
}


@pytest.fixture()
def product(client, user, auth):
    resp = client.post("/v1/product", json=PRODUCT, headers=auth)
    assert resp.status_code == 201
    return resp.get_json()


@pytest.fixture()
def other_auth(client):
    other = {"first_name": "Bob", "last_name": "Roe", "username": "bob@example.com", "password": "bob-password"}
    assert client.post("/v1/user", json=other).status_code == 201
    return basic(other["username"], other["password"])


def test_create_requires_auth(client):
    assert client.post("/v1/product", json=PRODUCT).status_code == 401


def test_create_and_get_public(client, product, user):
    assert product["owner_user_id"] == user["id"]
    resp = client.get(f"/v1/product/{product['id']}")
    assert resp.status_code == 200
    assert resp.get_json()["sku"] == "LAMP-001"


def test_get_errors(client):
    assert client.get("/v1/product/abc").status_code == 400
    assert client.get("/v1/product/999").status_code == 404


@pytest.mark.parametrize("change", [{"quantity": 101}, {"quantity": -1}, {"quantity": True}, {"name": ""}])
def test_create_validation(client, user, auth, change):
    assert client.post("/v1/product", json={**PRODUCT, **change}, headers=auth).status_code == 400


def test_duplicate_sku(client, product, auth):
    assert client.post("/v1/product", json=PRODUCT, headers=auth).status_code == 400


def test_put_replaces_and_keeps_sku(client, product, auth):
    pid = product["id"]
    new = {**PRODUCT, "name": "Floor Lamp", "quantity": 5}
    assert client.put(f"/v1/product/{pid}", json=new, headers=auth).status_code == 204
    assert client.get(f"/v1/product/{pid}").get_json()["name"] == "Floor Lamp"
    assert client.put(f"/v1/product/{pid}", json={**new, "sku": "X"}, headers=auth).status_code == 400
    assert client.put(f"/v1/product/{pid}", json={"name": "only"}, headers=auth).status_code == 400


def test_patch_partial(client, product, auth):
    pid = product["id"]
    assert client.patch(f"/v1/product/{pid}", json={"quantity": 3}, headers=auth).status_code == 204
    body = client.get(f"/v1/product/{pid}").get_json()
    assert body["quantity"] == 3 and body["name"] == PRODUCT["name"]
    assert client.patch(f"/v1/product/{pid}", json={}, headers=auth).status_code == 400


def test_only_owner_can_modify(client, product, other_auth):
    pid = product["id"]
    assert client.patch(f"/v1/product/{pid}", json={"quantity": 1}, headers=other_auth).status_code == 403
    assert client.delete(f"/v1/product/{pid}", headers=other_auth).status_code == 403


def test_delete(client, product, auth):
    pid = product["id"]
    assert client.delete(f"/v1/product/{pid}", headers=auth).status_code == 204
    assert client.get(f"/v1/product/{pid}").status_code == 404
