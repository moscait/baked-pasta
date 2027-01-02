# Build with the project's Maven wrapper (same Maven version as CI), on the same Java LTS line
# as the runtime image.
FROM docker.io/library/eclipse-temurin:24.0.2_12-jdk-noble@sha256:dacac8e9a0df0d2bd24e702b4431132875c249930b70555ebd7ca285b5bee684 AS build
WORKDIR /app

COPY mvnw pom.xml ./
COPY .mvn .mvn
RUN chmod +x mvnw && ./mvnw -B --no-transfer-progress dependency:go-offline
COPY src src
RUN ./mvnw -B --no-transfer-progress clean package -DskipTests

# Runtime image
FROM docker.io/library/eclipse-temurin:24.0.2_12-jdk-ubi10-minimal@sha256:51d69419f1f8f9a8c0685cdd6901a6bc3db670a53126967bb25c1e6641e9f523
WORKDIR /app

# Copy the JAR from the build stage
COPY --from=build /app/target/*.jar app.jar

# Writable heartbeat directory (mounted as a shared volume in the sandbox).
# Run as an unprivileged numeric UID; no root needed at runtime.
RUN mkdir -p /status && chown 1001:0 /status && chmod 775 /status
USER 1001

# Expose the application port
EXPOSE 8080

# Run the application
ENTRYPOINT ["java", "-jar", "app.jar"]
