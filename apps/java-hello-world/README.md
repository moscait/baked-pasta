# Java Hello World (Standard HTTP)

A minimal Spring Boot hello-world service serving plain HTTP on port `8080`.

This is the **unprotected** counterpart to [`../zt-java-hello-world/`](../zt-java-hello-world/).
Both directories hold the same application. To see what adding OpenZiti takes, compare them from
the repository root:

```bash
diff -ruN -x target -x README.md apps/java-hello-world apps/zt-java-hello-world
```

## Endpoints

| Path | Response |
| :--- | :--- |
| `GET /` | Redirects to the Swagger UI |
| `GET /hello` | `Hello world!` (`text/plain`) |
| `GET /hello?name=Alice` | `Hello, Alice!` (`text/plain`, capped at 100 characters) |

## Run locally

Needs Java 21 or later; the Maven wrapper downloads Maven itself.

```bash
./mvnw verify
./mvnw spring-boot:run
```

Then request `http://127.0.0.1:8080/hello?name=Baked+Pasta`.

## Run in the sandbox

`make sandbox-up` in the repository root starts it with the other example apps, at
`http://app.local:8080`.
