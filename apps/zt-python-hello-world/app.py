"""Simple Flask hello-world application bound to an OpenZiti overlay service."""

import logging
import os
import sys

from flask import Flask, Response, jsonify, request
from waitress import serve

MAX_NAME_LENGTH = 100

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
logger = logging.getLogger(__name__)

app = Flask(__name__)


@app.get("/")
@app.get("/hello")
def say_hello() -> Response:
    """Return a plain-text greeting.

    Always served as text/plain so a reflected ``name`` can never be
    interpreted as HTML by a browser (prevents reflected XSS).
    """
    name = request.args.get("name", "").strip()
    if not name:
        return Response("Hello world!", mimetype="text/plain")
    safe_name = name[:MAX_NAME_LENGTH]
    return Response(f"Hello, {safe_name}!", mimetype="text/plain")


@app.get("/health")
def health() -> Response:
    """Simple liveness endpoint."""
    return jsonify(status="ok")


def run_server() -> None:
    """Start the Waitress WSGI server bound to the configured OpenZiti service."""
    port = int(os.environ.get("PORT", "8080"))
    identity_file = os.environ.get("ZITI_IDENTITY_FILE", "").strip()
    service_name = os.environ.get("ZITI_SERVICE_NAME", "zt-python-hello-world").strip()

    if not identity_file:
        sys.exit("ZITI_IDENTITY_FILE must be set to the path of an enrolled OpenZiti identity JSON file.")
    if not os.path.isfile(identity_file):
        sys.exit(f"OpenZiti identity file not found: {identity_file}")
    if not service_name:
        sys.exit("ZITI_SERVICE_NAME must not be empty.")

    import openziti

    ztx, err = openziti.load(identity_file)
    if err != 0:
        sys.exit(f"Failed to load OpenZiti identity '{identity_file}': {openziti.strerror(err)}")

    bind_opts = {"ztx": ztx, "service": service_name}
    try:
        with openziti.monkeypatch(bindings={("0.0.0.0", port): bind_opts}):
            logger.info("Binding OpenZiti service '%s' (no underlay port exposed)", service_name)
            serve(app, host="0.0.0.0", port=port)
    finally:
        openziti.shutdown()


if __name__ == "__main__":
    run_server()
