import pytest
from app.main import create_app


@pytest.fixture
def client():
    app = create_app()
    app.testing = True
    return app.test_client()


def test_metadata(client, monkeypatch):
    monkeypatch.setenv("APP_ENV", "stage")
    monkeypatch.setenv("APP_VERSION", "123")
    assert client.get("/health").json == {"status": "ok"}
    assert client.get("/ready").json == {"status": "ready"}
    assert client.get("/version").json == {"version": "123"}
    assert client.get("/environment").json == {"environment": "stage"}
    response = client.get("/")
    assert b"Task Manager" in response.data
    assert response.headers["X-Frame-Options"] == "DENY"
    assert response.headers["Content-Security-Policy"]


def test_crud(client):
    assert client.get("/api/tasks").json == []
    response = client.post("/api/tasks", json={"title": "  Deploy  "})
    assert response.status_code == 201
    task = response.json
    assert task["title"] == "Deploy"
    assert task["done"] is False
    path = "/api/tasks/" + task["id"]
    assert client.get("/api/tasks").json == [task]
    assert client.patch(path, json={"done": True}).json["done"] is True
    assert client.delete(path).status_code == 204
    assert client.get("/api/tasks").json == []
    assert client.delete(path).status_code == 404
    assert client.patch(path, json={"done": False}).status_code == 404


@pytest.mark.parametrize("payload", [{}, {"title": ""}, {"title": 7}, {"title": "x"*201}, []])
def test_invalid_title(client, payload):
    assert client.post("/api/tasks", json=payload).status_code == 400


def test_invalid_payload(client):
    assert client.post("/api/tasks", data="not json").status_code == 400
    assert client.patch("/api/tasks/missing", json={"done": "yes"}).status_code == 400
    assert client.post("/api/tasks", json={"title": "x"*17000}).status_code == 413
