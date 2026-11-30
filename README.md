# Rails MCP POC

A proof-of-concept [Model Context Protocol](https://modelcontextprotocol.io) (MCP) server built with Ruby on Rails 8 and the official [`mcp`](https://github.com/modelcontextprotocol/ruby-sdk) gem. It exposes a small per-user notes API as MCP tools over HTTP, with bearer-token authentication.

## Features

- MCP endpoint at `POST /mcp` (JSON-RPC over HTTP, non-streaming)
- Three tools: `list_notes_tool`, `find_note_tool`, `create_note_tool`
- Per-user API tokens (only a SHA256 digest is stored)
- Every tool is scoped to the authenticated user, so users can't see each other's notes

## Requirements

- Ruby (see `.ruby-version`), Rails 8.1
- SQLite

## Setup

```bash
bundle install
bin/rails db:migrate db:seed
bin/rails 'mcp:token[you@example.com]'   # prints a token once; save it
bin/rails s
```

## Authentication

Send the token on every request:

```
Authorization: Bearer <token>
```

Missing or invalid tokens get `401`. Running `mcp:token` again for the same email rotates that user's token.

### Dev-only fallback

For testing through a hosted connector (which can't send a static bearer token), set `MCP_DEV_USER`. Requests with **no** token then run as that user:

```bash
MCP_DEV_USER=demo@example.com bin/rails s
```

This is unauthenticated access. Use it only on a temporary tunnel and never in production.

## Trying it

```bash
# List tools
curl -X POST localhost:3000/mcp \
  -H "Authorization: Bearer <token>" -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'

# Create a note
curl -X POST localhost:3000/mcp \
  -H "Authorization: Bearer <token>" -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"create_note_tool","arguments":{"title":"Hello","body":"First note"}}}'
```

Or use the [MCP Inspector](https://github.com/modelcontextprotocol/inspector):

```bash
npx @modelcontextprotocol/inspector
```

Choose **Streamable HTTP**, enter `http://localhost:3000/mcp`, and add the `Authorization` header.

## Using it from a remote MCP client

Hosted MCP clients can't reach `localhost`, so expose the server with a tunnel:

```bash
cloudflared tunnel --url http://localhost:3000   # or: ngrok http 3000
```

Add `<tunnel-url>/mcp` as a custom connector in your MCP client. Tunnel hosts (`*.trycloudflare.com`, `*.ngrok-free.app`, `*.ngrok.app`) are allowed in `config/environments/development.rb`; restart the server after changing that file.

Hosted connectors typically expect OAuth 2.1, not a static token, so per-user tokens work with curl and the Inspector but not with a real connector yet. See Limitations.

## Project layout

| Path | Purpose |
| --- | --- |
| `app/controllers/mcp_controller.rb` | Authenticates the request and handles MCP JSON-RPC |
| `app/mcp/*_tool.rb` | MCP tool definitions |
| `app/models/user.rb` | Users and token generation/lookup |
| `app/models/note.rb` | Notes, owned by a user |
| `lib/tasks/mcp.rake` | `mcp:token[email]` task |

## Adding a tool

1. Create a class in `app/mcp/` that subclasses `MCP::Tool`, with `description`, `input_schema` and `self.call(..., server_context:)`.
2. Query through `server_context[:user]` (for example `server_context[:user].notes`), never `Note.find`.
3. Add the class to `TOOLS` in `McpController`.

## Limitations

- No OAuth 2.1 flow (dynamic client registration, authorize and token endpoints), so hosted connectors can only be used with the dev-only fallback.
- Non-streaming transport (plain JSON responses), and a new MCP server is built per request.
- No automated tests yet.
