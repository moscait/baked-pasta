# Zero-Trust Java Hello World (OpenZiti)

A minimal Spring Boot hello-world service reachable only over an OpenZiti overlay service, using the
[OpenZiti Java SDK](https://github.com/openziti/ziti-sdk-jvm).

This is the **OpenZiti-protected** counterpart to [`../java-hello-world/`](../java-hello-world/).
Both directories hold the same application. To see what adding OpenZiti takes, compare them from
the repository root:

```bash
diff -ruN -x target -x README.md apps/java-hello-world apps/zt-java-hello-world
```

| File | What OpenZiti adds |
| :--- | :--- |
| `pom.xml` | The SDK dependency, and the Kotlin versions it needs |
| `src/main/resources/application.properties` | Listen on loopback only; name the service to bind |
| `src/main/java/com/example/demo/ZitiServiceBridge.java` | Binds the service and passes each overlay connection to Tomcat |

The controller, its tests and the application class are identical. The bridge exists because the SDK
has no integration for Spring Boot 4 yet (see D-08 in
[docs/DECISIONS.md](../../docs/DECISIONS.md)).

## Endpoints

| Path | Response |
| :--- | :--- |
| `GET /` | Redirects to the Swagger UI |
| `GET /hello` | `Hello world!` (`text/plain`) |
| `GET /hello?name=Alice` | `Hello, Alice!` (`text/plain`, capped at 100 characters) |

## Configuration

| Property | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `ziti.id` | To bind the service | none | Path to an enrolled OpenZiti identity JSON file (see `HelloZiti-host.example.json`). Without it the app answers on `127.0.0.1:8080` only |
| `ziti.serviceName` | No | `helloziti` | OpenZiti service to bind (the identity must have a Bind policy for it) |

## Run locally

Needs Java 21 or later; the Maven wrapper downloads Maven itself.

```bash
./mvnw verify
```

## Run in the sandbox

`make sandbox-up` in the repository root creates the service and identity and starts the app. With
the sandbox's `zt-host-client` identity enrolled, open `http://zt-app-local:8080`.
