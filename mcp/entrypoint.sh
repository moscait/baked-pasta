#!/bin/sh
# Loads the identity that ziti-mcp.sh setup stored, then serves MCP on stdin/stdout.
# stdout carries the protocol, so everything else goes to stderr.
set -eu
if [ ! -s /identity/identity.json ]; then
  echo "No OpenZiti identity for the MCP server. Run 'make mcp-setup' first." >&2
  exit 1
fi
# HOME is a tmpfs: the server's own copy of the credentials disappears with the container.
ziti-mcp-server init --auth-mode identity --identity-file /identity/identity.json >&2
if [ "$(cat /identity/access)" = write ]; then
  exec ziti-mcp-server run
fi
# Whoever holds an unused enrollment token can enroll as that router or device. The permissions set in
# ziti-mcp.sh hide the enrollments themselves, but router records include their token, so mask those
# fields and anything shaped like a JWT.
# (awk rather than sed: each line must be flushed at once, and BusyBox sed has no option for that.)
ziti-mcp-server run --read-only | awk '{
  gsub(/enrollmentToken\\": *\\"[^"\\]*/, "enrollmentToken\\\":\\\"[redacted]")
  gsub(/enrollmentJwt\\": *\\"[^"\\]*/, "enrollmentJwt\\\":\\\"[redacted]")
  gsub(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/, "[redacted]")
  print; fflush()
}'
