# OpenZiti MCP server (optional)

Lets an AI client such as Claude Code or Claude Desktop answer questions about your OpenZiti network, for example "which identities can reach zt-app?" or "is the edge router online?". It runs the official [OpenZiti MCP server](https://github.com/openziti/ziti-mcp-server) and works with both configurations.

It's an add-on: set it up on a running sandbox or deployment, without redeploying.

## Set up

| | Local sandbox | Deployed host (Oracle Cloud or any other) |
| :--- | :--- | :--- |
| **Add** | `make mcp-setup` | `make mcp-setup TARGET=user@host` |
| **Allow changes** | `make mcp-setup WRITE=1` | `make mcp-setup TARGET=user@host WRITE=1` |
| **Remove** | `make mcp-remove` | `make mcp-remove TARGET=user@host` |

Setup prints the command that adds the server to Claude Code. For other clients, use the full path to `mcp/ziti-mcp.sh` as the command, with these arguments:

```json
{
  "mcpServers": {
    "openziti-sandbox": { "command": "/path/to/baked-pasta/mcp/ziti-mcp.sh", "args": ["run"] },
    "openziti-remote":  { "command": "/path/to/baked-pasta/mcp/ziti-mcp.sh", "args": ["run", "--ssh", "user@host"] }
  }
}
```

A deployed host needs SSH key login that works without a prompt, and passwordless `sudo`. The default users on the Oracle Cloud images (`ubuntu`, `opc`) have both.

## How it works

The MCP server has no network listener. Your AI client runs `ziti-mcp.sh run`, which starts a container next to the controller, on this machine or over SSH, and talks to it through standard input and output. The container is removed when the session ends. No port is opened, and on a deployed host the management API stays internal.

## Security

- **It has its own identity.** Setup creates `baked-pasta-mcp` in the controller. The server never gets the admin password. The identity's key is kept in a container volume on the machine that runs the controller.
- **Read-only is enforced by the controller**, not only by the MCP server's `--read-only` option. Unused enrollment tokens are kept from the AI client, because anyone who has one can enroll as that device or router.
- **`WRITE=1` is powerful.** The AI client can create, change and delete services, policies, configs and identities, and can read enrollment tokens. It can't become an admin, or reset or delete the admin. Keep your client's approval prompt on for these tools.
- **Your AI provider sees the answers.** They include the names of identities and services, policies and addresses.
- **Login tools are always listed.** The server offers `loginUpdb` and similar tools even when read-only. Don't type the admin password into the chat: that would give the session admin rights on the controller.

## Notes

- After `docker compose down -v`, or a teardown and a new deployment, run `make mcp-setup` again. The new controller doesn't know the old identity.
- `make sandbox-down`, a redeploy and a teardown end open sessions. Reconnect from your AI client afterwards.
- In read-only mode a few tools report "Unauthorized": the summary, controllers, authenticators, enrollments and some fabric lists.
- To update the server, change the version and both checksums in [Dockerfile](Dockerfile), then run setup again.
