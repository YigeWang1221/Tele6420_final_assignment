def test_healthz_ok_and_headers(client):
    resp = client.get("/healthz")
    assert resp.status_code == 200
    assert resp.data == b""
    assert resp.headers["Cache-Control"] == "no-cache, no-store, must-revalidate"
    assert resp.headers["X-Content-Type-Options"] == "nosniff"
    assert "X-Served-By" in resp.headers


def test_healthz_rejects_query_and_body(client):
    assert client.get("/healthz?x=1").status_code == 400
    assert client.get("/healthz", data="payload").status_code == 400


def test_healthz_rejects_other_methods(client):
    for method in ("post", "put", "patch", "delete", "head", "options"):
        assert getattr(client, method)("/healthz").status_code == 405


def test_items_returns_seeded_names(client):
    resp = client.get("/items")
    assert resp.status_code == 200
    assert resp.get_json() == ["Laptop", "Keyboard", "Mouse", "Monitor", "Headphones"]


def test_init_db_is_idempotent(app, client):
    result = app.test_cli_runner().invoke(args=["init-db"])
    assert "inserted 0 item(s), 5 total" in result.output
    assert len(client.get("/items").get_json()) == 5


def test_unknown_route_is_json_404(client):
    resp = client.get("/nope")
    assert resp.status_code == 404
    assert resp.get_json() == {"error message": "not found"}
