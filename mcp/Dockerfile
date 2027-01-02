# Two images, built by mcp/ziti-mcp.sh.
#
# server: the OpenZiti MCP server (https://github.com/openziti/ziti-mcp-server), which has no official image.
# Installs the release binary after checking its SHA-256.
# To update: change the version and both checksums (from the release's checksums.txt) together.
FROM docker.io/library/alpine:3.25@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS server

ARG ZITI_MCP_VERSION=0.11.0
ARG SHA256_AMD64=49193f681592e5473d59aecd1d2ee185188aca8a021b9db687432eeacd0f7dcb
ARG SHA256_ARM64=18d65d6c1b97fb5cd249e31ffd2bad5ba7cac4789f2e42ce74eb6b06c432bc21

RUN set -eu; \
    case "$(uname -m)" in \
      x86_64)  arch=amd64; sum="$SHA256_AMD64" ;; \
      aarch64) arch=arm64; sum="$SHA256_ARM64" ;; \
      *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;; \
    esac; \
    wget -qO /tmp/mcp.tgz "https://github.com/openziti/ziti-mcp-server/releases/download/v${ZITI_MCP_VERSION}/ziti-mcp-server_linux_${arch}.tar.gz"; \
    echo "$sum  /tmp/mcp.tgz" | sha256sum -c -; \
    tar -xzf /tmp/mcp.tgz -C /usr/local/bin ziti-mcp-server; \
    rm /tmp/mcp.tgz; \
    mkdir /identity; chown 2171:2171 /identity; chmod 0700 /identity

COPY entrypoint.sh /entrypoint.sh
USER 2171:2171
ENV HOME=/tmp
ENTRYPOINT ["sh", "/entrypoint.sh"]

# inspector: the official MCP Inspector plus the server above. The Inspector starts stdio servers
# itself, so the server has to be inside the same container.
FROM ghcr.io/modelcontextprotocol/inspector:2.22.0@sha256:1ebb9d7be3078e5c752894428ff8b83bcf5861b485ef0fe738f56ddc9b280d9d AS inspector
COPY --from=server /usr/local/bin/ziti-mcp-server /usr/local/bin/ziti-mcp-server
COPY entrypoint.sh /entrypoint.sh
COPY inspector.json /inspector.json
# The user that can read the identity volume.
USER 2171:2171
ENV HOME=/tmp
CMD ["--web", "--config", "/inspector.json"]
