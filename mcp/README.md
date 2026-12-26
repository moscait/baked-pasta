# OpenZiti MCP server (optional)

Lets an AI client such as Claude Code or Claude Desktop answer questions about your OpenZiti network, for example "which identities can reach zt-app?" or "is the edge router online?". It runs the official [OpenZiti MCP server](https://github.com/openziti/ziti-mcp-server) and works with both configurations.

It's an add-on: set it up on a running sandbox or deployment, without redeploying.

## Quick start: local sandbox

```bash
make sandbox-up MCP=1    # start the sandbox with the MCP server
make mcp-inspector       # test it in your browser, without an AI
make mcp-clients         # show how to connect your AI client, with the paths filled in
```

To start from nothing, run `make sandbox-teardown` first. It deletes the sandbox's OpenZiti network and every identity enrolled in it.

## All commands

| | Local sandbox | Deployed host (Oracle Cloud or any other) |
| :--- | :--- | :--- |
| **Add** | `make mcp-setup` (or `make sandbox-up MCP=1`) | `make mcp-setup TARGET=user@host` |
| **Allow changes** | `make mcp-setup WRITE=1` | `make mcp-setup TARGET=user@host WRITE=1` |
| **Test** | `make mcp-inspector` | See [below](#test-it-with-the-mcp-inspector) |
| **Connect AI clients** | `make mcp-clients` | `make mcp-clients TARGET=user@host` |
| **Remove** | `make mcp-remove` | `make mcp-remove TARGET=user@host` |

A deployed host needs SSH key login that works without a prompt, and passwordless `sudo`. The default users on the Oracle Cloud images (`ubuntu`, `opc`) have both.

## Test it with the MCP Inspector

The [MCP Inspector](https://github.com/modelcontextprotocol/inspector) is a web page that lists a server's tools and runs them by hand. If something works here but not in your AI client, the problem is in the client's setup.

`make mcp-inspector` builds and starts it in a container (about 385 MB), then:

1. Open <http://127.0.0.1:6274/>.
2. Turn on the switch on the **openziti-sandbox** card.
3. Open **Tools**, pick **listServices** and click **Execute Tool**. The result should include `zt-app-secure-ui`.

It accepts connections only from your own machine. Stop it with `docker stop baked-pasta-mcp-inspector` (or `podman stop`); `make sandbox-down` also stops it.

For a deployed host, run the Inspector with Node.js (22.23.4 or later) instead, so that it can use your SSH key:

```bash
npx @modelcontextprotocol/inspector@2.21.0 -- /path/to/baked-pasta/mcp/ziti-mcp.sh run --ssh user@host
```

## Connect an AI client

`make mcp-clients` prints everything below with the right paths for your machine. Every client starts the same command: the full path to `mcp/ziti-mcp.sh`, with the argument `run` (plus `--ssh user@host` for a deployed host).

### Command-line clients

| Client | Command |
| :--- | :--- |
| Claude Code | `claude mcp add --scope user openziti-sandbox -- /path/to/baked-pasta/mcp/ziti-mcp.sh run` |
| Codex CLI (shared with the ChatGPT desktop app) | `codex mcp add openziti-sandbox -- /path/to/baked-pasta/mcp/ziti-mcp.sh run` |
| Gemini CLI | `gemini mcp add --scope user openziti-sandbox /path/to/baked-pasta/mcp/ziti-mcp.sh -- run` |
| Antigravity CLI | `agy mcp add openziti-sandbox -- /path/to/baked-pasta/mcp/ziti-mcp.sh run` |

Start a new session and type `/mcp` to check the connection.

### Desktop apps

Add this entry to the app's configuration file, then restart the app. If the file already has `mcpServers`, add only the inner part.

```json
{
  "mcpServers": {
    "openziti-sandbox": {
      "command": "/path/to/baked-pasta/mcp/ziti-mcp.sh",
      "args": ["run"]
    }
  }
}
```

| App | Where |
| :--- | :--- |
| Claude Desktop | macOS: `~/Library/Application Support/Claude/claude_desktop_config.json`<br>Windows: `%APPDATA%\Claude\claude_desktop_config.json`<br>Quit the app completely (⌘Q on a Mac) before you reopen it. |
| ChatGPT desktop | **Settings → MCP servers → Add server → STDIO**. The ChatGPT website can't use local servers. |
| Google Antigravity | `~/.gemini/config/mcp_config.json` |
| Cursor | `~/.cursor/mcp.json` |
| VS Code (Copilot) | `~/.copilot/mcp-config.json`; also add `"type": "stdio"` and `"tools": ["*"]` to the entry |
| Windsurf (now Devin Desktop) | `~/.config/devin/mcp_config.json` |

### Local AI: LM Studio, Osaurus and others

The full tool list takes about 11,000 tokens before you ask anything, which can fill a local model's context. `--essentials` offers 13 read tools instead (about 2,300 tokens, including the login tools the server always adds):

```json
{
  "mcpServers": {
    "openziti-sandbox": {
      "command": "/path/to/baked-pasta/mcp/ziti-mcp.sh",
      "args": ["run", "--essentials"]
    }
  }
}
```

- **LM Studio** (0.3.17 or later): in the right sidebar, open the **Program** tab, then **Install → Edit mcp.json**. Add the entry, save, and turn the server on in your chat.
- **Osaurus**: paste the entry into a chat and approve the review card. Or go to **Settings → Tools & MCP → Services → Add Service → Custom Server** and enter the full path followed by `run --essentials` as the stdio command. Then start a new chat.

Use a model that supports tool calling, and set its context length to 16K or more if your machine allows. With a local model, the answers about your network stay on your machine.

### First questions to try

- "List my OpenZiti services."
- "Which identities can reach zt-app-secure-ui, and through which policies?"
- "Is the edge router online?"

These instructions were checked against each vendor's documentation in December 2026. Menus change, so look for "MCP" in the app's settings if yours differs.

## How it works

The MCP server has no network listener. Your AI client runs `ziti-mcp.sh run`, which starts a container next to the controller, on this machine or over SSH, and talks to it through standard input and output. The container is removed when the session ends. No port is opened, and on a deployed host the management API stays internal.

## Security

- **It has its own identity.** Setup creates `baked-pasta-mcp` in the controller. The server never gets the admin password. The identity's key is kept in a container volume on the machine that runs the controller.
- **Read-only is enforced by the controller**, not only by the MCP server's `--read-only` option. Unused enrollment tokens are kept from the AI client, because anyone who has one can enroll as that device or router.
- **`WRITE=1` is powerful.** The AI client can create, change and delete services, policies, configs and identities, and can read enrollment tokens. It can't become an admin, or reset or delete the admin. Keep your client's approval prompt on for these tools.
- **A cloud AI provider sees the answers.** They include the names of identities and services, policies and addresses.
- **Login tools are always listed.** The server offers `loginUpdb` and similar tools even when read-only. Don't type the admin password into the chat: that would give the session admin rights on the controller.

## Notes

- After a teardown and a new start, run `make mcp-setup` again (or use `make sandbox-up MCP=1`). The new controller doesn't know the old identity.
- `make sandbox-down`, a redeploy and a teardown end open sessions. Reconnect from your AI client afterwards.
- **If a client can't connect**, first check that `make mcp-inspector` works. Then check that the path in the client's configuration is complete and that the sandbox is running.
- In read-only mode a few tools report "Unauthorized": the summary, controllers, authenticators, enrollments and some fabric lists.
- To update the server, change the version and both checksums in [Dockerfile](Dockerfile), then run setup again.
