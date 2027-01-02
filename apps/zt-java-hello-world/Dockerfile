# Build with the project's Maven wrapper (same Maven version as CI), on the same Java LTS line
# as the runtime image.
FROM docker.io/library/eclipse-temurin:21.0.13.1_2-jdk-noble@sha256:94b1944cddd1829ecf6adec6f7b0dd9eb8727320d91309cf053ee9429baf5630 AS build
WORKDIR /app

COPY mvnw pom.xml ./
COPY .mvn .mvn
RUN chmod +x mvnw && ./mvnw -B --no-transfer-progress dependency:go-offline
COPY src src
RUN ./mvnw -B --no-transfer-progress clean package -DskipTests

# Runtime image
FROM docker.io/library/eclipse-temurin:21.0.13.1_2-jdk-ubi10-minimal@sha256:1d9901323e6950c332b35a249955ae8aed6e686b9f22a3aee7ab7594d143bbd2
WORKDIR /app

# Copy the JAR from the build stage
COPY --from=build /app/target/*.jar app.jar

# Run as an unprivileged numeric UID; no root needed at runtime.
USER 1001

# No EXPOSE: the app is reached over the OpenZiti overlay and has no port on the container network.

# Run the application
ENTRYPOINT ["java", "-jar", "app.jar"]
