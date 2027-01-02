"""Simple Flask hello-world application (standard HTTP, no OpenZiti)."""

import logging
import os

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
    """Start the Waitress WSGI server on the configured TCP port."""
    port = int(os.environ.get("PORT", "8080"))
    logger.info("Listening on http://0.0.0.0:%d", port)
    serve(app, host="0.0.0.0", port=port)


if __name__ == "__main__":
    run_server()
