from pathlib import Path
import sys
from unittest.mock import patch

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import app as hello_app  # noqa: E402


@pytest.fixture
def client():
    hello_app.app.config["TESTING"] = True
    with hello_app.app.test_client() as test_client:
        yield test_client


def test_root_returns_default_greeting(client):
    response = client.get("/")
    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert response.get_data(as_text=True) == "Hello world!"


def test_hello_no_name_returns_hello_world(client):
    response = client.get("/hello")
    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert response.get_data(as_text=True) == "Hello world!"


def test_hello_blank_name_returns_hello_world(client):
    response = client.get("/hello?name=%20%20%20")
    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert response.get_data(as_text=True) == "Hello world!"


def test_hello_with_name_returns_personalized_greeting(client):
    response = client.get("/hello?name=Baked+Pasta")
    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert response.get_data(as_text=True) == "Hello, Baked Pasta!"


def test_hello_browser_accept_header_is_served_as_plain_text(client):
    """Serves text/plain even when a browser asks for HTML (prevents reflected XSS)."""
    response = client.get(
        "/hello",
        query_string={"name": "<script>alert(1)</script>"},
        headers={"Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
    )
    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert response.get_data(as_text=True) == "Hello, <script>alert(1)</script>!"


def test_hello_long_name_is_truncated(client):
    long_name = "a" * 500
    response = client.get("/hello", query_string={"name": long_name})
    assert response.status_code == 200
    assert response.get_data(as_text=True) == f"Hello, {'a' * 100}!"


def test_health_returns_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_run_server_uses_configured_port(monkeypatch):
    monkeypatch.setenv("PORT", "9090")
    with patch.object(hello_app, "serve") as mock_serve:
        hello_app.run_server()
        mock_serve.assert_called_once_with(hello_app.app, host="0.0.0.0", port=9090)
