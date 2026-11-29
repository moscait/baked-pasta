# Build with the project's Maven wrapper (same Maven version as CI), on the same Java LTS line
# as the runtime image.
FROM eclipse-temurin:21.0.13.1_2-jdk-noble@sha256:5f9489c60984e9715afba8e7da353e9d78d2a38c0517662f5cc29fc8094efe1f AS build
WORKDIR /app

COPY mvnw pom.xml ./
COPY .mvn .mvn
RUN chmod +x mvnw && ./mvnw -B --no-transfer-progress dependency:go-offline
COPY src src
RUN ./mvnw -B --no-transfer-progress clean package -DskipTests

# Runtime image
FROM eclipse-temurin:21.0.13.1_2-jdk-ubi10-minimal@sha256:b78dcbc3a3ccb800ab0d9fe7897ba20f692e478d94c505bb54745f5b33226a7e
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
