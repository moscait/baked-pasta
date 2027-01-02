# Python Hello World (Standard HTTP)

A minimal Python + Flask + Waitress hello-world service serving plain HTTP on port `8080`.

This is the **unprotected** counterpart to [`../zt-python-hello-world/`](../zt-python-hello-world/).
Both directories run the exact same Flask application — the only difference is that
`zt-python-hello-world` adds the OpenZiti Python SDK (`openziti`) to bind directly to an
OpenZiti overlay service with zero listening underlay ports:

```bash
diff -u apps/python-hello-world/app.py apps/zt-python-hello-world/app.py
```

## Endpoints

| Path | Response |
| :--- | :--- |
| `GET /` | `Hello world!` (`text/plain`) |
| `GET /hello` | `Hello world!` (`text/plain`) |
| `GET /hello?name=Alice` | `Hello, Alice!` (`text/plain`, capped at 100 characters) |
| `GET /health` | `{"status": "ok"}` (`application/json`) |

## Run locally

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/pytest
.venv/bin/python app.py
```

Then request `http://127.0.0.1:8080/hello?name=Baked+Pasta`.

## Run in a container

```bash
docker build -t python-hello-world .
docker run --rm -p 127.0.0.1:8081:8080 python-hello-world
```

`make sandbox-up` in the repository root also starts it with the other example apps, at
`http://127.0.0.1:8081`.
