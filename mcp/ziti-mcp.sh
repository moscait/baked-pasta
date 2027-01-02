#!/usr/bin/env bash
# Optional add-on: the OpenZiti MCP server, which lets an AI client inspect (or manage) the OpenZiti
# network. Works with the local sandbox and with a host deployed by deploy-ziti.sh.
#
# Usage: mcp/ziti-mcp.sh <command> [--ssh USER@HOST] [--write] [--essentials]
#   setup    build the image and create the server's own OpenZiti identity. Read-only unless --write
#            is given. Running it again replaces the identity, e.g. to change the access level.
#   inspect  start the MCP Inspector, a web page for trying the server without an AI (sandbox only)
#   clients  show how to connect Claude, ChatGPT, Gemini, LM Studio, Osaurus and others
#   run      serve MCP on stdin/stdout. Your AI client runs this; it is not meant for a terminal.
#            --essentials offers a short list of read tools, for models that run locally.
#   stop     end running MCP sessions and the Inspector
#   remove   end sessions, then delete the identity (also from the controller) and the images
#   --ssh    act on a deployed host instead of this machine (needs passwordless sudo there)
#
# The server has no network listener: each AI client session starts its own container, here or over
# SSH, and the container is removed when the session ends. CONTAINER_ENGINE=docker|podman overrides
# the container engine.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REMOTE_DIR=/opt/openziti/mcp
IMAGE=localhost/baked-pasta-ziti-mcp:local
INSPECTOR_IMAGE=localhost/baked-pasta-mcp-inspector:local
INSPECTOR=baked-pasta-mcp-inspector
INSPECTOR_PORT=6274
VOLUME=baked-pasta-ziti-mcp
LABEL=baked-pasta.component=ziti-mcp
CONTROLLER=ziti-controller.local
IDENTITY=baked-pasta-mcp

# Enforced by the controller, whatever the MCP server or the AI client asks for. Neither level is an
# admin or can become one. READ is not the broader admin_readonly, because that includes pending
# enrollments, whose tokens let the holder enroll as someone else's device.
READ_PERMISSIONS=auth-policy.read,ca.read,config.read,config-type.read,edge-router-policy.read,external-jwt-signer.read,identity.read,ops.read,posture-check.read,router.read,service.read,service-edge-router-policy.read,service-policy.read,terminator.read
WRITE_PERMISSIONS=admin_readonly,config,service,service-policy,edge-router-policy,service-edge-router-policy,identity,enrollment,terminator,posture-check

usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; }
die() { echo "Error: $*" >&2; exit 1; }

COMMAND="${1:-}"
[ $# -gt 0 ] && shift
SSH_HOST=""
ACCESS="read"
ESSENTIALS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --ssh) SSH_HOST="${2:-}"; [ -n "$SSH_HOST" ] || die "--ssh needs USER@HOST."; shift 2 ;;
    --write) ACCESS="write"; shift ;;
    --essentials) ESSENTIALS=(--essentials); shift ;;
    *) die "unknown option '$1'." ;;
  esac
done
case "$COMMAND" in
  setup|inspect|clients|run|stop|remove) ;;
  -h|--help|help) usage; exit 0 ;;
  *) usage >&2; exit 1 ;;
esac

CLIENT_NAME=openziti-sandbox
CLIENT_ARGS=(run)
MAKE_TARGET=""
if [ -n "$SSH_HOST" ]; then
  CLIENT_NAME=openziti-remote
  CLIENT_ARGS=(run --ssh "$SSH_HOST")
  MAKE_TARGET=" TARGET=$SSH_HOST"
fi

print_next_steps() {
  echo
  echo "Next steps:"
  if [ -n "$SSH_HOST" ]; then
    echo "  1. Test it without an AI, using the MCP Inspector (needs Node.js):"
    echo "       npx @modelcontextprotocol/inspector@2.21.0 -- $HERE/ziti-mcp.sh ${CLIENT_ARGS[*]}"
  else
    echo "  1. Test it without an AI: install and open the MCP Inspector (runs in a container):"
    echo "       make mcp-inspector"
  fi
  echo "  2. Connect Claude, ChatGPT, Gemini, LM Studio, Osaurus and others:"
  echo "       make mcp-clients$MAKE_TARGET"
}

# JSON entry used by most clients. "$@" is added to the arguments.
print_json() {
  local arg json=""
  for arg in "${CLIENT_ARGS[@]}" "$@"; do json="$json${json:+, }\"$arg\""; done
  cat <<EOF
      {
        "mcpServers": {
          "$CLIENT_NAME": {
            "command": "$HERE/ziti-mcp.sh",
            "args": [$json]
          }
        }
      }
EOF
}

print_clients() {
  local run
  run="$(printf '%q ' "$HERE/ziti-mcp.sh" "${CLIENT_ARGS[@]}")"
  run="${run% }"
  cat <<EOF
COMMAND-LINE CLIENTS: run one command, then check with /mcp in a new session
  Claude Code       claude mcp add --scope user $CLIENT_NAME -- $run
  Codex, ChatGPT    codex mcp add $CLIENT_NAME -- $run
  Gemini CLI        gemini mcp add --scope user $CLIENT_NAME $HERE/ziti-mcp.sh -- ${CLIENT_ARGS[*]}
  Antigravity CLI   agy mcp add $CLIENT_NAME -- $run

DESKTOP APPS: add this entry to the app's configuration file, then restart the app
$(print_json)
  Claude Desktop    ~/Library/Application Support/Claude/claude_desktop_config.json (macOS)
  ChatGPT desktop   Settings > MCP servers > Add server > STDIO (or use the Codex command above)
  Antigravity       ~/.gemini/config/mcp_config.json
  Cursor            ~/.cursor/mcp.json
  VS Code Copilot   ~/.copilot/mcp-config.json (also add "type": "stdio" and "tools": ["*"])
  Windsurf/Devin    ~/.config/devin/mcp_config.json

LOCAL AI: this entry offers fewer tools, because the full list takes about 11,000 tokens of context
$(print_json --essentials)
  LM Studio         Program tab (right sidebar) > Install > Edit mcp.json
  Osaurus           paste the entry into a chat and approve it, or
                    Settings > Tools & MCP > Services > Add Service > Custom Server (stdio command)
  Use a model that supports tool calling.

If a file already has "mcpServers", add only the inner "$CLIENT_NAME" part to it.
More detail and troubleshooting: mcp/README.md
EOF
}

if [ "$COMMAND" = clients ]; then print_clients; exit 0; fi

# --- On a deployed host: run this same script there, as root (it needs the container engine). ---
if [ -n "$SSH_HOST" ]; then
  [[ "$SSH_HOST" =~ ^[A-Za-z0-9]([A-Za-z0-9._@-]*[A-Za-z0-9])?$ ]] || die "invalid --ssh target '$SSH_HOST'."
  case "$COMMAND" in
    setup)
      COPYFILE_DISABLE=1 tar --no-xattrs -czf - -C "$HERE" Dockerfile entrypoint.sh inspector.json ziti-mcp.sh |
        ssh -T "$SSH_HOST" "sudo -n sh -c 'test -d /opt/openziti || { echo \"No deployment in /opt/openziti; run deploy-ziti.sh first.\" >&2; exit 1; }; mkdir -p $REMOTE_DIR && tar -xzf - --no-same-owner -C $REMOTE_DIR'"
      REMOTE_ARGS=setup
      [ "$ACCESS" = write ] && REMOTE_ARGS="setup --write"
      ssh -T "$SSH_HOST" "sudo -n env ZITI_MCP_REMOTE=1 bash $REMOTE_DIR/ziti-mcp.sh $REMOTE_ARGS" </dev/null
      print_next_steps
      exit 0
      ;;
    inspect) die "inspect works with the local sandbox. For a deployed host, with Node.js installed, run:
  npx @modelcontextprotocol/inspector@2.21.0 -- $HERE/ziti-mcp.sh run --ssh $SSH_HOST" ;;
    run) exec ssh -T -o BatchMode=yes -o ServerAliveInterval=30 "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh run ${ESSENTIALS[*]:-}" ;;
    stop) exec ssh -T "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh stop" ;;
    remove) exec ssh -T "$SSH_HOST" "sudo -n bash $REMOTE_DIR/ziti-mcp.sh remove && sudo -n rm -rf $REMOTE_DIR" ;;
  esac
fi

# --- On this machine ---
# Desktop AI clients start commands with a minimal PATH.
PATH="$PATH:/usr/local/bin:/opt/homebrew/bin:/opt/podman/bin"
# A "docker" command that is really Podman (the podman-docker package) counts as podman.
ENGINE="${CONTAINER_ENGINE:-}"
if [ -z "$ENGINE" ]; then
  case "$(docker --version 2>/dev/null || true)" in
    ""|*[Pp]odman*) ENGINE=podman ;;
    *) ENGINE=docker ;;
  esac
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
# Hosts deployed before OpenZiti 2.0.9 run the quickstart image, which keeps ziti outside the PATH.
Z="$(command -v ziti || echo /var/openziti/ziti-bin/ziti)"
HOME="$(mktemp -d)"; export HOME ZITI_CONFIG_DIR="$HOME"
trap 'rm -rf "$HOME"' EXIT
# Deployed hosts serve the management API on its own internal port; the sandbox uses 1280 for both.
CTRL="https://localhost:${ZITI_MGMT_PORT:-1280}"
# Right after a start the controller needs a moment before it accepts logins and changes.
for _ in $(seq 1 30); do
  if "$Z" edge login "$CTRL" -u "$ZITI_USER" -p "$ZITI_PWD" -y >/dev/null 2>"$HOME/err" &&
    "$Z" ops cluster list -j 2>>"$HOME/err" | grep -q '"leader":true'; then READY=1; break; fi
  sleep 2
done
[ -n "${READY:-}" ] ||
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
    "$ENGINE" build -q --target server -t "$IMAGE" "$HERE" >/dev/null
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
    [ -n "${ZITI_MCP_REMOTE:-}" ] || print_next_steps
    ;;
  run)
    controller_running || die "the OpenZiti controller is not running."
    "$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 || die "the MCP server is not set up. Run 'make mcp-setup' first."
    # Shares the controller's network namespace: the management API is not published on deployed
    # hosts, and the controller's certificate always covers localhost.
    exec "$ENGINE" run --rm -i --label "$LABEL" --network "container:$CONTROLLER" \
      --read-only --tmpfs /tmp:mode=1777 --cap-drop ALL --security-opt no-new-privileges --memory 256m \
      -v "$VOLUME:/identity:ro" "$IMAGE" ${ESSENTIALS[@]+"${ESSENTIALS[@]}"}
    ;;
  inspect)
    controller_running || die "the OpenZiti controller is not running. Start the sandbox with 'make sandbox-up MCP=1'."
    "$ENGINE" volume inspect "$VOLUME" >/dev/null 2>&1 || die "the MCP server is not set up. Run 'make mcp-setup' first."
    [ -z "$("$ENGINE" exec "$CONTROLLER" printenv ZITI_MGMT_PORT 2>/dev/null)" ] ||
      die "inspect works with the local sandbox only."
    echo "==> Building the MCP Inspector image (slower the first time)..."
    "$ENGINE" build -q --target inspector -t "$INSPECTOR_IMAGE" "$HERE" >/dev/null
    if [ -n "$("$ENGINE" ps -aq --filter "name=^$INSPECTOR\$")" ]; then "$ENGINE" rm -f "$INSPECTOR" >/dev/null; fi
    # On the sandbox network rather than the controller's own namespace, so that it can publish a port.
    # Loopback only: whoever reaches the Inspector can use the MCP server.
    NETWORK="$("$ENGINE" inspect -f '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{"\n"}}{{end}}' "$CONTROLLER" | head -n 1)"
    "$ENGINE" run -d --rm --name "$INSPECTOR" --label "$LABEL" --network "$NETWORK" \
      -p "127.0.0.1:$INSPECTOR_PORT:6274" --tmpfs /tmp:mode=1777 --cap-drop ALL \
      --security-opt no-new-privileges --memory 512m -v "$VOLUME:/identity:ro" "$INSPECTOR_IMAGE" >/dev/null
    for _ in $(seq 1 30); do
      if curl -fs -o /dev/null "http://127.0.0.1:$INSPECTOR_PORT/"; then UP=1; break; fi
      sleep 1
    done
    [ -n "${UP:-}" ] || { "$ENGINE" logs --tail 20 "$INSPECTOR" >&2; die "the MCP Inspector did not start."; }
    echo "✔ The MCP Inspector is running: http://127.0.0.1:$INSPECTOR_PORT/"
    echo "  1. Turn on the switch on the openziti-sandbox card to connect."
    echo "  2. Open Tools, pick listServices and click Execute Tool. The result should include"
    echo "     zt-app-secure-ui. Then connect your AI client: make mcp-clients"
    echo "  Stop it with: $ENGINE stop $INSPECTOR"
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
    "$ENGINE" rmi "$IMAGE" "$INSPECTOR_IMAGE" >/dev/null 2>&1 || true
    echo "✔ The OpenZiti MCP server was removed. Also remove it from your AI client's configuration."
    ;;
esac
