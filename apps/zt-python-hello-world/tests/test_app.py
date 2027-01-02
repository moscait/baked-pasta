from pathlib import Path
import sys
from unittest.mock import MagicMock, patch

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


def test_run_server_requires_identity_file_env(monkeypatch):
    monkeypatch.delenv("ZITI_IDENTITY_FILE", raising=False)
    with pytest.raises(SystemExit, match="ZITI_IDENTITY_FILE"):
        hello_app.run_server()


def test_run_server_fails_when_identity_file_missing(monkeypatch, tmp_path):
    missing = tmp_path / "does-not-exist.json"
    monkeypatch.setenv("ZITI_IDENTITY_FILE", str(missing))
    with pytest.raises(SystemExit, match="not found"):
        hello_app.run_server()


def test_run_server_binds_openziti_service_and_serves(monkeypatch, tmp_path):
    identity_file = tmp_path / "identity.json"
    identity_file.write_text("{}", encoding="utf-8")
    monkeypatch.setenv("ZITI_IDENTITY_FILE", str(identity_file))
    monkeypatch.setenv("ZITI_SERVICE_NAME", "zt-python-hello-world")
    monkeypatch.setenv("PORT", "8080")

    fake_ztx = object()
    cm = MagicMock()
    cm.__enter__.return_value = None
    cm.__exit__.return_value = False

    fake_openziti = MagicMock()
    fake_openziti.load.return_value = (fake_ztx, 0)
    fake_openziti.monkeypatch.return_value = cm

    with (
        patch.dict(sys.modules, {"openziti": fake_openziti}),
        patch.object(hello_app, "serve") as mock_serve,
    ):
        hello_app.run_server()

    fake_openziti.load.assert_called_once_with(str(identity_file))
    fake_openziti.monkeypatch.assert_called_once_with(
        bindings={("0.0.0.0", 8080): {"ztx": fake_ztx, "service": "zt-python-hello-world"}}
    )
    mock_serve.assert_called_once_with(hello_app.app, host="0.0.0.0", port=8080)
    fake_openziti.shutdown.assert_called_once_with()
