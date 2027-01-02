# ==============================================================================
# Top-Level Makefile for Baked Pasta: Demo Apps & Zero-Trust Infrastructure
# ==============================================================================
# This Makefile automatically discovers subdirectories containing maven projects
# (by looking for 'pom.xml') and provides targets to build Maven projects and
# their corresponding Docker images, run the local sandbox, or deploy the
# routable OpenZiti Zero-Trust Infrastructure.

# Detect all Maven apps (directories containing a pom.xml)
APP_DIRS := $(dir $(wildcard */pom.xml))
APPS     := $(patsubst %/,%,$(APP_DIRS))

# Detect all Python apps (directories containing a requirements.txt)
PYTHON_APP_DIRS := $(dir $(wildcard */requirements.txt))
PYTHON_APPS     := $(patsubst %/,%,$(PYTHON_APP_DIRS))
PYTHON          ?= python3

# Options passed to maven build. Can be overridden from command line.
# Example: make maven-build MVN_FLAGS="" (to run tests)
MVN_FLAGS ?= -DskipTests

# Container engine: docker if it is installed, otherwise podman. A "docker" command that is really
# Podman (the podman-docker package) counts as podman. make does not see shell aliases.
# Example: make sandbox-up CONTAINER_ENGINE=podman
ifeq ($(origin CONTAINER_ENGINE),undefined)
CONTAINER_ENGINE := $(shell if command -v podman >/dev/null 2>&1 && { ! command -v docker >/dev/null 2>&1 || docker --version 2>/dev/null | grep -qi podman; }; then echo podman; else echo docker; fi)
endif
# "podman compose" hands over to docker-compose or podman-compose, one of which must be installed.
COMPOSE ?= $(CONTAINER_ENGINE) compose
# Keep Podman from copying this computer's /etc/hosts into the containers (see the file for why).
# Docker ignores this variable.
CONTAINERS_CONF_OVERRIDE ?= $(CURDIR)/scripts/podman/containers.conf
export CONTAINERS_CONF_OVERRIDE

# Stop with a clear message when the container engine is missing.
.PHONY: check-engine
check-engine:
	@command -v '$(CONTAINER_ENGINE)' >/dev/null 2>&1 || { \
		echo "Error: '$(CONTAINER_ENGINE)' was not found. Install Docker or Podman first (see Requirements in README.md)." >&2; \
		echo "       On Fedora: sudo dnf install podman podman-compose" >&2; \
		exit 1; \
	}

# Docker registry/namespace prefix (optional, e.g. "myregistry.io/origname/")
DOCKER_REGISTRY ?=
# Docker image tag
DOCKER_TAG ?= latest

# Default target
.PHONY: all
all: maven-build docker-build

# Maven build target for all Java apps
.PHONY: maven-build
maven-build: $(addprefix maven-build-,$(APPS))

# Test target for all Python apps
.PHONY: python-test
python-test: $(addprefix python-test-,$(PYTHON_APPS))

# Docker build target for all apps (Java and Python)
.PHONY: docker-build
docker-build: $(addprefix docker-build-,$(APPS)) $(addprefix docker-build-,$(PYTHON_APPS))

# Clean target for all apps (Java and Python)
.PHONY: clean
clean: $(addprefix clean-,$(APPS)) $(addprefix clean-,$(PYTHON_APPS))

# Define rules for each app dynamically
define APP_RULES
.PHONY: maven-build-$(1)
maven-build-$(1):
	@echo "==> Building Maven project in directory: $(1)..."
	@if [ -f $(1)/mvnw ]; then \
		cd $(1) && ./mvnw clean package $$(MVN_FLAGS); \
	else \
		cd $(1) && mvn clean package $$(MVN_FLAGS); \
	fi

.PHONY: docker-build-$(1)
docker-build-$(1): check-engine maven-build-$(1)
	@echo "==> Building Docker image for $(1)..."
	@if [ -f $(1)/Dockerfile ]; then \
		$$(CONTAINER_ENGINE) build -t $$(DOCKER_REGISTRY)$(1):$$(DOCKER_TAG) $(1); \
	else \
		echo "No Dockerfile found in $(1), skipping docker build."; \
	fi

.PHONY: clean-$(1)
clean-$(1):
	@echo "==> Cleaning Maven project in directory: $(1)..."
	@if [ -f $(1)/mvnw ]; then \
		cd $(1) && ./mvnw clean; \
	else \
		cd $(1) && mvn clean; \
	fi
endef

# Evaluate rules for each app
$(foreach app,$(APPS),$(eval $(call APP_RULES,$(app))))

# Define rules for each Python app dynamically
define PYTHON_APP_RULES
.PHONY: python-test-$(1)
python-test-$(1):
	@echo "==> Testing Python project in directory: $(1)..."
	@if [ ! -x $(1)/.venv/bin/pytest ]; then \
		$(PYTHON) -m venv $(1)/.venv && $(1)/.venv/bin/pip install -q -r $(1)/requirements-dev.txt; \
	fi
	@cd $(1) && .venv/bin/pytest

.PHONY: docker-build-$(1)
docker-build-$(1): check-engine
	@echo "==> Building Docker image for $(1)..."
	@if [ -f $(1)/Dockerfile ]; then \
		$$(CONTAINER_ENGINE) build -t $$(DOCKER_REGISTRY)$(1):$$(DOCKER_TAG) $(1); \
	else \
		echo "No Dockerfile found in $(1), skipping docker build."; \
	fi

.PHONY: clean-$(1)
clean-$(1):
	@echo "==> Cleaning Python project in directory: $(1)..."
	@rm -rf $(1)/.venv $(1)/.pytest_cache $(1)/__pycache__ $(1)/tests/__pycache__
endef

$(foreach app,$(PYTHON_APPS),$(eval $(call PYTHON_APP_RULES,$(app))))

# ==============================================================================
# Mode A: Local Developer Sandbox (Full Demo Environment)
# ==============================================================================
.PHONY: sandbox-up sandbox-down sandbox-teardown sandbox-logs sandbox-status sandbox-python-up sandbox-python-down

# Add the OpenZiti MCP server for AI clients to the sandbox (see mcp/README.md).
# Example: make sandbox-up MCP=1
MCP ?=

# Put a random sandbox admin password in .env (mode 600) if it has none, or an empty one.
# Other settings in .env are kept.
.PHONY: sandbox-env
sandbox-env:
	@if ! grep -q '^OPENZITI_ADMIN_PASSWORD=.' .env 2>/dev/null; then \
		echo "==> Generating a random OpenZiti sandbox admin password in .env..."; \
		umask 077; \
		pw="$$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)"; \
		if [ "$${#pw}" -ne 24 ]; then echo "Error: could not generate a password." >&2; exit 1; fi; \
		kept="$$(grep -v '^OPENZITI_ADMIN_PASSWORD=$$' .env 2>/dev/null)"; \
		printf '%s\n' $${kept:+"$$kept"} "OPENZITI_ADMIN_PASSWORD=$$pw" > .env.tmp && mv .env.tmp .env || exit 1; \
		echo "    Admin password stored in .env (user: admin)."; \
	fi

# Admin console for both configurations:
#   zac        OpenZiti Admin Console (default, static SPA)
#   bpc        Baked Pasta Console Web edition (static SPA)
#   bpc-vaadin Baked Pasta Console Vaadin edition (server-side JVM container)
# For an unreleased BPC, pass BPC_DIR=<checkout> (builds web/ or vaadin/ Docker image locally)
# or BPC_ZIP=<archive> (web edition only).
# Example: make sandbox-up CONSOLE=bpc-vaadin
CONSOLE ?= $(or $(BAKED_PASTA_CONSOLE),zac)
CONSOLE_ENV = BAKED_PASTA_CONSOLE='$(CONSOLE)' $(if $(BPC_DIR),BPC_DIR='$(BPC_DIR)',) $(if $(BPC_ZIP),BPC_ZIP='$(BPC_ZIP)',)

# How admins reach the Configuration 2 console (deploy-ziti.sh --console-access):
#   cloudflare  Cloudflare Tunnel + Access (default)
#   ziti        only over the OpenZiti overlay, as http://console.ziti/ (no Cloudflare Tunnel)
#   both        either way
# Example: make ziti-ssh TARGET=user@host ADVERTISE=ziti.example.com ACCESS=ziti
ACCESS ?= $(or $(BAKED_PASTA_CONSOLE_ACCESS),cloudflare)
ACCESS_ENV = BAKED_PASTA_CONSOLE_ACCESS='$(ACCESS)'

# Install the selected console (or build the local Vaadin image when BPC_DIR is set).
# Kept as is when that console is already installed; FORCE=1 replaces it.
.PHONY: sandbox-console
sandbox-console:
ifeq ($(CONSOLE),bpc-vaadin)
	@if [ -n "$(BPC_DIR)" ]; then \
		echo "==> Building Baked Pasta Console (Vaadin) image from $(BPC_DIR)/vaadin..."; \
		DOCKER_BUILDKIT=1 $(CONTAINER_ENGINE) build -t baked-pasta-console-vaadin:local "$(BPC_DIR)/vaadin"; \
	else \
		echo "==> Using Baked Pasta Console (Vaadin) container image."; \
	fi
else
	@$(CONSOLE_ENV) ./scripts/fetch-console.sh sandbox $(if $(FORCE),--force,)
endif

sandbox-up: check-engine sandbox-env sandbox-console
	@echo "==> Starting local developer sandbox (ports bound to 127.0.0.1, console: $(CONSOLE))..."
ifeq ($(CONSOLE),bpc-vaadin)
	@BAKED_PASTA_CONSOLE=bpc-vaadin $(if $(BPC_DIR),BPC_VAADIN_IMAGE=baked-pasta-console-vaadin:local,) $(COMPOSE) --profile vaadin up -d
else
	@BAKED_PASTA_CONSOLE='$(CONSOLE)' $(COMPOSE) up -d
endif
ifneq ($(filter 1 yes true,$(MCP)),)
	@$(MAKE) --no-print-directory mcp-setup TARGET=
endif
	@echo ""
	@echo "✔ The sandbox is up. It can take a minute to finish setting up."
	@echo "  Start page:     http://menu.local:8080"
	@echo "  Admin console:  https://zt.local:8443/zac/"
	@echo "                  User admin; for the password, run: make admin-password"

# Print the local sandbox's console login. sandbox-up doesn't show it, because its output gets shared.
.PHONY: admin-password
admin-password:
	@pw=$$(sed -n 's/^OPENZITI_ADMIN_PASSWORD=//p' .env 2>/dev/null | tail -n 1); \
	if [ -z "$$pw" ]; then echo "No sandbox password yet. Run 'make sandbox-up' first." >&2; exit 1; fi; \
	echo "User:     admin"; \
	echo "Password: $$pw"

# The Vaadin console is optional. Include its profile only if its container exists, because
# podman-compose prints an error for each container it can't find.
VAADIN_PROFILE = $(if $(shell $(CONTAINER_ENGINE) container inspect console-vaadin.local >/dev/null 2>&1 && echo yes),--profile vaadin,)

sandbox-down: check-engine
	@echo "==> Stopping local developer sandbox..."
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh stop
	@$(COMPOSE) $(VAADIN_PROFILE) down

# Layer the parallel Python hello-world apps onto the local sandbox
sandbox-python-up: check-engine sandbox-env sandbox-console
	@echo "==> Starting local developer sandbox with Python hello-world apps (console: $(CONSOLE))..."
ifeq ($(CONSOLE),bpc-vaadin)
	@BAKED_PASTA_CONSOLE=bpc-vaadin $(if $(BPC_DIR),BPC_VAADIN_IMAGE=baked-pasta-console-vaadin:local,) $(COMPOSE) -f docker-compose.yaml -f docker-compose.python.yaml --profile vaadin up -d --build
else
	@BAKED_PASTA_CONSOLE='$(CONSOLE)' $(COMPOSE) -f docker-compose.yaml -f docker-compose.python.yaml up -d --build
endif
	@echo ""
	@echo "✔ The sandbox is up with the Python hello-world apps."
	@echo "  Standard Python app:    http://127.0.0.1:8081/hello"
	@echo "  Zero-Trust Python app:  http://zt-python-hello-world-local:8080/hello (via OpenZiti)"

sandbox-python-down: check-engine
	@echo "==> Stopping local developer sandbox (including Python hello-world apps)..."
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh stop
	@$(COMPOSE) -f docker-compose.yaml -f docker-compose.python.yaml $(VAADIN_PROFILE) down

# Delete the sandbox with its data: controller database, certificates, identities, MCP server.
# Keeps .env, downloaded images and the console. YES=1 skips the prompt.
sandbox-teardown: check-engine
	@if [ -z "$(filter 1 yes true,$(YES))" ]; then \
		printf "This deletes the sandbox's OpenZiti network, including every enrolled identity. Continue? [y/N] "; \
		read -r answer; case "$$answer" in y|Y|yes) ;; *) echo "Cancelled."; exit 1 ;; esac; \
	fi
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh remove
	@$(COMPOSE) $(VAADIN_PROFILE) down -v
	@echo "✔ The sandbox and its data were deleted."
	@echo "  If you enrolled this computer: OpenZiti Desktop Edge still has the old zt-host-client"
	@echo "  identity, which no longer works. This script can't remove it, so"
	@echo "  select it in the app and click the minus button. After the next 'make sandbox-up',"
	@echo "  download a new token from http://menu.local:8080 and add it."

sandbox-logs: check-engine
	@$(COMPOSE) logs -f

sandbox-status: check-engine
	@$(COMPOSE) ps

# ==============================================================================
# Mode B: Routable OpenZiti Infrastructure (Edge Controller, Router, Console via Cloudflare)
# ==============================================================================
.PHONY: ziti-deploy ziti-check-token ziti-ssh ziti-admin-token ziti-teardown ziti-up ziti-down ziti-logs ziti-status console-fetch console-build console-update

ziti-deploy:
	@echo "==> Running automated OpenZiti Zero-Trust Infrastructure deployment..."
	@$(CONSOLE_ENV) $(ACCESS_ENV) ./deploy-ziti.sh

# Decode CLOUDFLARE_TUNNEL_TOKEN locally and print the tunnel ID it belongs to (deploys nothing).
ziti-check-token:
	@./deploy-ziti.sh --check-token

ziti-ssh:
	@if [ -z "$(TARGET)" ]; then \
		echo "Usage: make ziti-ssh TARGET=user@host [TOKEN=eyJh...] [ADVERTISE=ziti.example.com] [DNS_TOKEN=cf_dns_tok] [USER=admin] [PASSWORD=secret] [QUICK=1] [ACCESS=cloudflare|ziti|both]" && \
		echo "       Prefer exporting CLOUDFLARE_TUNNEL_TOKEN / CLOUDFLARE_DNS_API_TOKEN / OPENZITI_ADMIN_PASSWORD" && \
		echo "       instead of TOKEN=/DNS_TOKEN=/PASSWORD= (make arguments are visible in ps)." && exit 1; \
	fi
	@$(if $(TOKEN),CLOUDFLARE_TUNNEL_TOKEN='$(TOKEN)',) \
	 $(if $(DNS_TOKEN),CLOUDFLARE_DNS_API_TOKEN='$(DNS_TOKEN)',) \
	 $(if $(PASSWORD),OPENZITI_ADMIN_PASSWORD='$(PASSWORD)',) \
	 $(CONSOLE_ENV) $(ACCESS_ENV) ./deploy-ziti.sh --ssh '$(TARGET)' $(if $(ADVERTISE),--advertise-address '$(ADVERTISE)',) $(if $(filter command line,$(origin USER)),-u '$(USER)',) $(if $(QUICK),--quick,)

# Copy the first admin device's enrollment token (ACCESS=ziti or both) from the host to
# ./console-admin.jwt (mode 0600, git-ignored), then enroll it in a Ziti client (Ziti Desktop
# Edge, ziti-edge-tunnel) and open http://console.ziti/. Needs passwordless sudo on the host.
ziti-admin-token:
	@if [ -z "$(TARGET)" ]; then echo "Usage: make ziti-admin-token TARGET=user@host" && exit 1; fi
	@umask 077 && ssh '$(TARGET)' 'sudo -n cat /opt/openziti/console-admin/console-admin.jwt' > console-admin.jwt.tmp \
		&& mv console-admin.jwt.tmp console-admin.jwt \
		&& echo "==> Saved console-admin.jwt (valid 24 hours from the last deploy). Enroll it, then delete the file." \
		|| { rm -f console-admin.jwt.tmp; echo "No token on $(TARGET): console-admin may already be enrolled, or console access over OpenZiti is off. Redeploy to issue a new one."; exit 1; }

# Pin a Baked Pasta Console release (checks it against GitHub's checksum and updates the pin in
# scripts/fetch-console.sh, NOTICE and README.md). Review and commit, then deploy as usual.
# Example: make bpc-pin VERSION=v0.1.2   (default: latest)
.PHONY: bpc-pin
bpc-pin:
	@./scripts/pin-bpc.sh $(or $(VERSION),latest)

# Install the selected console (CONSOLE=zac|bpc, see above) into infrastructure/console/.
# deploy-ziti.sh does this automatically. FORCE=1 replaces a custom build.
console-fetch:
	@$(CONSOLE_ENV) ./scripts/fetch-console.sh infrastructure $(if $(FORCE),--force,)

# Build the Admin Console from source into infrastructure/console/ (default: upstream main).
# Example: make console-build REPO=https://github.com/you/ziti-console.git REF=my-branch
# Or a local checkout: make console-build FROM_DIR=../ziti-console
console-build:
	@./scripts/build-console.sh $(if $(REPO),--repo '$(REPO)',) $(if $(REF),--ref '$(REF)',) $(if $(FROM_DIR),--from-dir '$(FROM_DIR)',)

# Push infrastructure/console/ and the nginx config to a running deployment (no token needed).
console-update:
	@if [ -z "$(TARGET)" ]; then echo "Usage: make console-update TARGET=user@host" && exit 1; fi
	@$(CONSOLE_ENV) ./deploy-ziti.sh --ssh '$(TARGET)' --update-console

# Tear down remote infrastructure over SSH. KEEP_DATA=1 preserves PKI/credentials; YES=1 skips the prompt.
ziti-teardown:
	@if [ -z "$(TARGET)" ]; then \
		echo "Usage: make ziti-teardown TARGET=user@host [KEEP_DATA=1] [YES=1]" && exit 1; \
	fi
	@./deploy-ziti.sh --ssh $(TARGET) --teardown $(if $(KEEP_DATA),--keep-data,) $(if $(YES),--yes,)

# The manual stack always serves the console through Cloudflare. For ACCESS=ziti or both, deploy
# with deploy-ziti.sh (make ziti-deploy / ziti-ssh), which also creates the OpenZiti service.
ziti-up: check-engine
	@if [ "$(ACCESS)" != cloudflare ]; then echo "make ziti-up supports only ACCESS=cloudflare; use make ziti-deploy or ziti-ssh for ACCESS=$(ACCESS)." && exit 1; fi
	@echo "==> Starting OpenZiti Infrastructure stack (console: $(CONSOLE))..."
ifeq ($(CONSOLE),bpc-vaadin)
	@CONSOLE_NGINX_CONF=default.vaadin.conf $(COMPOSE) -f infrastructure/docker-compose.cloudflare.yaml --profile vaadin up -d
else
	@$(COMPOSE) -f infrastructure/docker-compose.cloudflare.yaml up -d
endif

ziti-down: check-engine
	@echo "==> Stopping OpenZiti Infrastructure stack..."
	@$(COMPOSE) -f infrastructure/docker-compose.cloudflare.yaml --profile vaadin down

ziti-logs: check-engine
	@$(COMPOSE) -f infrastructure/docker-compose.cloudflare.yaml logs -f

ziti-status: check-engine
	@$(COMPOSE) -f infrastructure/docker-compose.cloudflare.yaml ps

# ==============================================================================
# Optional, either mode: OpenZiti MCP server for AI clients (see mcp/README.md)
# ==============================================================================
# Without TARGET these act on the local sandbox; with it, on a host deployed by deploy-ziti.sh.
# Read-only unless WRITE=1. Run mcp-setup again to change that.
# Example: make mcp-setup            make mcp-setup TARGET=user@host
# mcp-inspector opens a web page for testing the server; mcp-clients shows how to connect AI apps.
.PHONY: mcp-setup mcp-inspector mcp-clients mcp-remove

mcp-setup:
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh setup $(if $(TARGET),--ssh '$(TARGET)',) $(if $(filter 1 yes true,$(WRITE)),--write,)

mcp-inspector:
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh inspect $(if $(TARGET),--ssh '$(TARGET)',)

mcp-clients:
	@./mcp/ziti-mcp.sh clients $(if $(TARGET),--ssh '$(TARGET)',)

mcp-remove:
	@CONTAINER_ENGINE='$(CONTAINER_ENGINE)' ./mcp/ziti-mcp.sh remove $(if $(TARGET),--ssh '$(TARGET)',)

# ==============================================================================
# Optional: Oracle Cloud (OCI) host for Mode B (see infrastructure/oracle-cloud/README.md)
# ==============================================================================
.PHONY: oci-init oci-plan oci-apply oci-output oci-destroy

OCI_DIR := infrastructure/oracle-cloud
# Prefer OpenTofu, fall back to Terraform. Override with TF=terraform.
TF ?= $(shell command -v tofu >/dev/null 2>&1 && echo tofu || echo terraform)

oci-init:
	@test -f $(OCI_DIR)/terraform.tfvars || { echo "Create $(OCI_DIR)/terraform.tfvars first (cp $(OCI_DIR)/terraform.tfvars.example $(OCI_DIR)/terraform.tfvars)"; exit 1; }
	@$(TF) -chdir=$(OCI_DIR) init

oci-plan:
	@$(TF) -chdir=$(OCI_DIR) plan

oci-apply:
	@$(TF) -chdir=$(OCI_DIR) apply

oci-output:
	@$(TF) -chdir=$(OCI_DIR) output

oci-destroy:
	@$(TF) -chdir=$(OCI_DIR) destroy
