# Zero-Trust Python Hello World (OpenZiti)

A minimal Python + Flask + Waitress hello-world service bound directly to an OpenZiti overlay
service using the [OpenZiti Python SDK](https://github.com/openziti/ziti-sdk-py).

This is the **OpenZiti-protected** counterpart to [`../python-hello-world/`](../python-hello-world/).
Both directories run the exact same Flask application — OpenZiti is the only difference:

```bash
diff -u python-hello-world/app.py zt-python-hello-world/app.py
```

Because Waitress runs inside `openziti.monkeypatch(bindings=...)`, no TCP port is opened on the
host or container network. Only identities granted a **Dial** policy for the configured OpenZiti
service can reach the application.

## Endpoints

| Path | Response |
| :--- | :--- |
| `GET /` | `Hello world!` (`text/plain`) |
| `GET /hello` | `Hello world!` (`text/plain`) |
| `GET /hello?name=Alice` | `Hello, Alice!` (`text/plain`, capped at 100 characters) |
| `GET /health` | `{"status": "ok"}` (`application/json`) |

## Configuration

| Environment variable | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `ZITI_IDENTITY_FILE` | Yes | — | Path to an enrolled OpenZiti identity JSON file (see `HelloZiti-host.example.json`) |
| `ZITI_SERVICE_NAME` | No | `zt-python-hello-world` | OpenZiti service name to bind (the identity must have a Bind policy for it) |
| `PORT` | No | `8080` | Internal port key matched by the `openziti.monkeypatch` binding table |

## Run tests locally

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/pytest
```

## Run against an OpenZiti network

> [!NOTE]
> Running directly on a Linux host requires OpenSSL 3 (`libcrypto.so.3` and `libssl.so.3`) for
> `openziti`'s bundled `libziti.so`. The container image (`Dockerfile`) already includes OpenSSL 3.

1. Create a service (e.g. `zt-python-hello-world`), a host identity with a **Bind** policy, and a
   client identity with a **Dial** policy (plus an `intercept.v1` config).
2. Enroll the host identity token:
   ```bash
   .venv/bin/python -m openziti enroll --jwt host.jwt --identity HelloZiti-host.json
   ```
   (`HelloZiti-host.json` is git-ignored because it contains a private key.)
3. Start the app:
   ```bash
   ZITI_IDENTITY_FILE=HelloZiti-host.json ZITI_SERVICE_NAME=zt-python-hello-world .venv/bin/python app.py
   ```

## Run with the local Baked Pasta sandbox

Layer `docker-compose.python.yaml` onto the local sandbox (no edits to `docker-compose.yaml`
needed):

```bash
make sandbox-python-up
```

This starts:
- `python-hello-world` on `http://127.0.0.1:8081` (ordinary HTTP, no OpenZiti)
- `zt-python-hello-world` with **no open ports**, bound to OpenZiti service `zt-python-hello-world`
  and reachable over the overlay at `http://zt-python-hello-world-local:8080` using the sandbox's
  `zt-host-client` identity.
