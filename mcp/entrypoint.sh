#!/bin/sh
# Loads the identity that ziti-mcp.sh setup stored, then serves MCP on stdin/stdout.
# stdout carries the protocol, so everything else goes to stderr.
set -eu

CONTROLLER=""
set_tools='*'
while [ $# -gt 0 ]; do
  case "$1" in
    # Address to use instead of the stored localhost one, for a container on the sandbox network.
    --controller) CONTROLLER="$2"; shift 2 ;;
    # A short list for local models: every tool definition takes up part of the model's context.
    --essentials)
      set_tools=listIdentities,listIdentity,listIdentityServices,getIdentityPolicyAdvice,listServices,listService,listServiceIdentities,listServicePolicies,listEdgeRouters,listEdgeRouterPolicies,listServiceEdgeRouterPolicies,listConfigs,listTerminators
      shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [ ! -s /identity/identity.json ]; then
  echo "No OpenZiti identity for the MCP server. Run 'make mcp-setup' first." >&2
  exit 1
fi
# HOME is not kept: the server's own copy of the credentials disappears with the container.
IDENTITY=/identity/identity.json
if [ -n "$CONTROLLER" ]; then
  umask 077
  IDENTITY="$(mktemp)"
  sed "s#https://localhost:[0-9]*#https://$CONTROLLER#" /identity/identity.json > "$IDENTITY"
fi
ziti-mcp-server init --auth-mode identity --identity-file "$IDENTITY" >&2
if [ "$(cat /identity/access)" = write ]; then
  exec ziti-mcp-server run --tools "$set_tools"
fi
# Whoever holds an unused enrollment token can enroll as that router or device. The permissions set in
# ziti-mcp.sh hide the enrollments themselves, but router records include their token, so mask those
# fields and anything shaped like a JWT.
# (awk rather than sed: each line must be flushed at once, and BusyBox sed has no option for that.)
# mawk (in the Inspector image) also needs to be told not to buffer its input.
AWK="awk"
if awk -W version 2>&1 </dev/null | grep -q mawk; then AWK="awk -W interactive"; fi
ziti-mcp-server run --read-only --tools "$set_tools" | $AWK '{
  gsub(/enrollmentToken\\": *\\"[^"\\]*/, "enrollmentToken\\\":\\\"[redacted]")
  gsub(/enrollmentJwt\\": *\\"[^"\\]*/, "enrollmentJwt\\\":\\\"[redacted]")
  gsub(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/, "[redacted]")
  print; fflush()
}'
