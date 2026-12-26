# OpenZiti MCP server (https://github.com/openziti/ziti-mcp-server), which has no official image.
# Installs the release binary after checking its SHA-256. Built by mcp/ziti-mcp.sh setup.
# To update: change the version and both checksums (from the release's checksums.txt) together.
FROM docker.io/library/alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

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
