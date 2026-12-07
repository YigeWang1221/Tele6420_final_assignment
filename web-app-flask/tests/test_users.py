from conftest import USER, basic


def test_create_user_hides_password(user):
    assert user["username"] == USER["username"]
    assert "password" not in user
    assert user["verified"] is False


def test_duplicate_username_rejected(client, user):
    assert client.post("/v1/user", json=USER).status_code == 400


def test_invalid_user_payloads(client):
    bad = [
        {**USER, "username": "not-an-email"},
        {**USER, "password": "short"},
        {**USER, "first_name": "J4ne"},
        {k: v for k, v in USER.items() if k != "last_name"},
    ]
    for payload in bad:
        assert client.post("/v1/user", json=payload).status_code == 400
    assert client.post("/v1/user", data="not json").status_code == 400


def test_get_self_requires_auth(client, user, auth):
    uid = user["id"]
    assert client.get(f"/v1/user/{uid}").status_code == 401
    assert client.get(f"/v1/user/{uid}", headers=basic(USER["username"], "wrong-pass")).status_code == 401
    resp = client.get(f"/v1/user/{uid}", headers=auth)
    assert resp.status_code == 200
    assert resp.get_json()["id"] == uid


def test_cannot_read_other_user(client, user, auth):
    assert client.get("/v1/user/999", headers=auth).status_code == 403
    assert client.get("/v1/user/abc", headers=auth).status_code == 400


def test_update_user(client, user, auth):
    uid = user["id"]
    new = {**USER, "first_name": "Janet", "password": "new-password"}
    assert client.put(f"/v1/user/{uid}", json=new, headers=auth).status_code == 204
    new_auth = basic(USER["username"], "new-password")
    assert client.get(f"/v1/user/{uid}", headers=new_auth).get_json()["first_name"] == "Janet"


def test_update_cannot_change_username(client, user, auth):
    payload = {**USER, "username": "other@example.com"}
    assert client.put(f"/v1/user/{user['id']}", json=payload, headers=auth).status_code == 400
