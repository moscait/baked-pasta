#!/usr/bin/env bash
# Optional add-on: the OpenZiti MCP server, which lets an AI client inspect (or manage) the OpenZiti
# network. Works with the local sandbox and with a host deployed by deploy-ziti.sh.
#
# Usage: mcp/ziti-mcp.sh <command> [--ssh USER@HOST] [--write]
#   setup    build the image and create the server's own OpenZiti identity. Read-only unless --write
#            is given. Running it again replaces the identity, e.g. to change the access level.
#   run      serve MCP on stdin/stdout. Your AI client runs this; it is not meant for a terminal.
#   stop     end running MCP sessions
#   remove   end sessions, then delete the identity (also from the controller) and the image
#   --ssh    act on a deployed host instead of this machine (needs passwordless sudo there)
#
# The server has no network listener: each AI client session starts its own container, here or over
# SSH, and the container is removed when the session ends. CONTAINER_ENGINE=docker|podman overrides
# the container engine.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REMOTE_DIR=/opt/openziti/mcp
IMAGE=localhost/baked-pasta-ziti-mcp:local
VOLUME=baked-pasta-ziti-mcp
LABEL=baked-pasta.component=ziti-mcp
CONTROLLER=ziti-controller.local
IDENTITY=baked-pasta-mcp

# Enforced by the controller, whatever the MCP server or the AI client asks for. Neither level is an
# admin or can become one. READ is not the broader admin_readonly, because that includes pending
# enrollments, whose tokens let the holder enroll as someone else's device.
READ_PERMISSIONS=auth-policy.read,ca.read,config.read,config-type.read,edge-router-policy.read,external-jwt-signer.read,identity.read,ops.read,posture-check.read,router.read,service.read,service-edge-router-policy.read,service-policy.read,terminator.read
WRITE_PERMISSIONS=admin_readonly,config,service,service-policy,edge-router-policy,service-edge-router-policy,identity,enrollment,terminator,posture-check

usage() { sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; }
die() { echo "Error: $*" >&2; exit 1; }

COMMAND="${1:-}"
[ $# -gt 0 ] && shift
SSH_HOST=""
ACCESS="read"
while [ $# -gt 0 ]; do
  case "$1" in
    --ssh) SSH_HOST="${2:-}"; [ -n "$SSH_HOST" ] || die "--ssh needs USER@HOST."; shift 2 ;;
    --write) ACCESS="write"; shift ;;
    *) die "unknown option '$1'." ;;
  esac
done
case "$COMMAND" in
  setup|run|stop|remove) ;;
  -h|--help|help) usage; exit 0 ;;
  *) usage >&2; exit 1 ;;
esac

print_client_config() {
  local args=("$HERE/ziti-mcp.sh" run) name=openziti-sandbox
  if [ -n "$SSH_HOST" ]; then args+=(--ssh "$SSH_HOST"); name=openziti-remote; fi
  echo
  echo "Add it to Claude Code:"
  printf '  claude mcp add %s --' "$name"; printf ' %q' "${args[@]}"; echo
  echo "Other clients: use the command $HERE/ziti-mcp.sh with the arguments: ${args[*]:1}"
}

# --- On a deployed host: run this same script there, as root (it needs the container engine). ---
if [ -n "$SSH_HOST" ]; then
  [[ "$SSH_HOST" =~ ^[A-Za-z0-9]([A-Za-z0-9._@-]*[A-Za-z0-9])?$ ]] || die "invalid --ssh target '$SSH_HOST'."
  case "$COMMAND" in
    setup)
      COPYFILE_DISABLE=1 tar --no-xattrs -czf - -C "$HERE" Dockerfile entrypoint.sh ziti-mcp.sh |
        ssh -T "$SSH_HOST" "sudo -n sh -c 'test -d /opt/openziti || { echo \"No deployment in /opt/openziti; run deploy-ziti.sh first.\" >&2; exit 1; }; mkdir -p $REMOTE_DIR && tar -xzf - --no-same-owner -C $REMOTE_DIR'"
      REMOTE_ARGS=setup
      [ "$ACCESS" = write ] && REMOTE_ARGS="setup --write"
      ssh -T "$SSH_HOST" "sudo -n env ZITI_MCP_REMOTE=1 bash $REMOTE_DIR/ziti-mcp.sh $REMOTE_ARGS" </dev/null
      print_client_config
      exit 0
      ;;
    run) exec ssh -T -o BatchMode=yes -o ServerAliveInterval=30 "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh run" ;;
    stop) exec ssh -T "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh stop" ;;
    remove) exec ssh -T "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh remove && sudo -n rm -rf $REMOTE_DIR" ;;
  esac
fi

# --- On this machine ---
# Desktop AI clients start commands with a minimal PATH.
PATH="$PATH:/usr/local/bin:/opt/homebrew/bin:/opt/podman/bin"
ENGINE="${CONTAINER_ENGINE:-}"
if [ -z "$ENGINE" ]; then
  if command -v docker >/dev/null 2>&1; then ENGINE=docker; else ENGINE=podman; fi
fi
command -v "$ENGINE" >/dev/null 2>&1 || die "neither docker nor podman was found."

controller_running() { [ "$("$ENGINE" inspect -f '{{.State.Running}}' "$CONTROLLER" 2>/dev/null)" = true ]; }

stop_sessions() {
  local ids
  ids="$("$ENGINE" ps -aq --filter "label=$LABEL")"
  if [ -n "$ids" ]; then
    # Word splitting is intended: one container ID per line.
    # shellcheck disable=SC2086
    "$ENGINE" rm -f $ids >/dev/null
  fi
}

# Runs bash code from stdin inside the controller, logged in as the admin whose credentials that
# container already has. The CLI's session file lives in a private temporary directory.
in_controller() {
  { cat <<'EOS'
set -euo pipefail
umask 077
Z=/var/openziti/ziti-bin/ziti
HOME="$(mktemp -d)"; export HOME ZITI_CONFIG_DIR="$HOME"
trap 'rm -rf "$HOME"' EXIT
# Deployed hosts serve the management API on its own internal port; the sandbox uses 1280 for both.
CTRL="https://localhost:${ZITI_MGMT_PORT:-1280}"
"$Z" edge login "$CTRL" -u "$ZITI_USER" -p "$ZITI_PWD" -y >/dev/null 2>"$HOME/err" ||
  { echo "Could not log in to the controller:" >&2; cat "$HOME/err" >&2; exit 1; }
delete_identity() {
  if "$Z" edge list identities "name = \"$1\"" -j | jq -e '.data | length > 0' >/dev/null; then
    "$Z" edge delete identity "$1" >&2
  fi
}
EOS
    cat
  } | "$ENGINE" exec -i "$CONTROLLER" bash -s -- "$@"
}

case "$COMMAND" in
  setup)
    controller_running || die "the OpenZiti controller is not running. Start the sandbox (make sandbox-up) or deploy first."
    echo "==> Building the MCP server image..."
    "$ENGINE" build -q -t "$IMAGE" "$HERE" >/dev/null
    stop_sessions
    PERMISSIONS="$READ_PERMISSIONS"
    [ "$ACCESS" = write ] && PERMISSIONS="$WRITE_PERMISSIONS"
    echo "==> Creating the OpenZiti identity $IDENTITY (access: $ACCESS)..."
    IDENTITY_JSON="$(in_controller "$IDENTITY" "$PERMISSIONS" <<'EOS'
delete_identity "$1"
"$Z" edge create identity "$1" --permissions "$2" -o "$HOME/id.jwt" >&2
"$Z" edge enroll "$HOME/id.jwt" -o "$HOME/id.json" >&2
jq -c --arg ctrl "$CTRL" '.ztAPI = $ctrl' "$HOME/id.json"
EOS
)"
    # The key goes straight into a volume only the MCP container mounts; it never touches this disk
    # in plain files or appears in process arguments.
    printf '%s\n' "$IDENTITY_JSON" | "$ENGINE" run --rm -i --network none -v "$VOLUME:/identity" --entrypoint sh "$IMAGE" -c \
      'umask 077; cat > /identity/identity.json; echo "$1" > /identity/access' sh "$ACCESS"
    echo "✔ The OpenZiti MCP server is ready (access: $ACCESS)."
    [ -n "${ZITI_MCP_REMOTE:-}" ] || print_client_config
    ;;
  run)
    controller_running || die "the OpenZiti controller is not running."
    "$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 || die "the MCP server is not set up. Run 'make mcp-setup' first."
    # Shares the controller's network namespace: the management API is not published on deployed
    # hosts, and the controller's certificate always covers localhost.
    exec "$ENGINE" run --rm -i --label "$LABEL" --network "container:$CONTROLLER" \
      --read-only --tmpfs /tmp:mode=1777 --cap-drop ALL --security-opt no-new-privileges --memory 256m \
      -v "$VOLUME:/identity:ro" "$IMAGE"
    ;;
  stop) stop_sessions ;;
  remove)
    stop_sessions
    if controller_running; then
      in_controller "$IDENTITY" <<<'delete_identity "$1"'
    else
      echo "The controller is not running, so the identity $IDENTITY stays registered there." >&2
    fi
    "$ENGINE" volume rm "$VOLUME" >/dev/null 2>&1 || true
    "$ENGINE" rmi "$IMAGE" >/dev/null 2>&1 || true
    echo "✔ The OpenZiti MCP server was removed. Also remove it from your AI client's configuration."
    ;;
esac
