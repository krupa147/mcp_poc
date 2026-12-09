# Rails MCP POC

A proof-of-concept [Model Context Protocol](https://modelcontextprotocol.io) (MCP) server built with Ruby on Rails 8 and the official [`mcp`](https://github.com/modelcontextprotocol/ruby-sdk) gem. It exposes a small per-user notes API to AI clients as MCP tools and to other systems as a versioned REST API, behind per-client API keys with rate limits, monthly quotas and usage metering.

## Features

- MCP endpoint at `POST /mcp` (JSON-RPC over HTTP, non-streaming)
- Three tools: `list_notes_tool`, `find_note_tool`, `create_note_tool`
- Versioned REST API: `GET/POST /api/v1/notes`, `GET /api/v1/notes/:id`
- **Per-client API keys** (`mk_<prefix>_<secret>`): only a SHA256 digest is stored; the prefix identifies a key without revealing it; keys can be revoked
- **Rate limits and quotas per key**: requests per minute and an optional monthly quota, returned as `X-RateLimit-*` / `X-Quota-*` headers, with `429` and `Retry-After` when exceeded
- **Usage metering**: every request made with a key is recorded (endpoint, MCP tool or REST action, status, duration), and `GET /api/v1/usage` reports it per operation
- Every tool and endpoint is scoped to the key's user, so users can't see each other's notes

## Requirements

- Ruby (see `.ruby-version`), Rails 8.1
- SQLite

## Setup

```bash
bundle install
bin/rails db:migrate db:seed
bin/rails 'mcp:key[you@example.com,Claude Desktop,60,10000]'   # prints the key once; save it
bin/rails s
```

## API keys

Send the key on every request, to both `/mcp` and `/api/v1`:

```
Authorization: Bearer mk_<prefix>_<secret>
```

Missing, invalid or revoked keys get `401`.

| Task | What it does |
| --- | --- |
| `bin/rails 'mcp:key[email,name,per_minute,monthly_quota]'` | Issue a key (per-minute limit defaults to 60; quota optional, unlimited if blank) |
| `bin/rails 'mcp:keys[email]'` | List a user's keys with limits, usage this month and last use |
| `bin/rails 'mcp:usage[prefix]'` | This month's usage for a key, per operation |
| `bin/rails 'mcp:revoke[prefix]'` | Revoke a key |

Legacy per-user tokens from `mcp:token[email]` still authenticate, but they have no limits and aren't metered. Prefer API keys.

## Rate limits, quotas and metering

Each key has a requests-per-minute limit and an optional monthly quota. Every response carries the current state:

```
X-RateLimit-Limit: 60
X-RateLimit-Remaining: 57
X-Quota-Limit: 10000
X-Quota-Remaining: 9412
```

When a limit is hit the request is rejected before it reaches the tool, isn't counted, and gets:

```
HTTP/1.1 429 Too Many Requests
Retry-After: 42

{"error":"Rate limit exceeded","reason":"rate_limited","retry_after":42}
```

`reason` is `rate_limited` (per minute) or `quota_exceeded` (monthly; `Retry-After` points to the start of next month).

Every request that gets past the limits is stored as a `UsageEvent`. MCP calls are recorded by tool (`tools/call:create_note_tool`, `tools/list`, ...), REST calls by action. A key can read its own usage:

```bash
curl localhost:3000/api/v1/usage -H "Authorization: Bearer <key>"
```

```json
{
  "key": { "name": "Claude Desktop", "prefix": "mk_ab12cd34_…", "last_used_at": "..." },
  "limits": { "requests_per_minute": 60, "monthly_quota": 10000, "used_this_month": 588, "remaining_this_month": 9412 },
  "period": { "from": "2026-12-01T00:00:00Z", "to": "..." },
  "usage": {
    "total": 588, "errors": 3,
    "by_operation": [
      { "endpoint": "mcp", "operation": "tools/call:list_notes_tool", "count": 402 },
      { "endpoint": "api/v1/notes", "operation": "index", "count": 120 }
    ]
  }
}
```

Pass `?from=YYYY-MM-DD&to=YYYY-MM-DD` for another period. Limits are counted from the usage table, so they hold across server processes without a shared cache.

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

# REST: list and create notes
curl localhost:3000/api/v1/notes -H "Authorization: Bearer <key>"
curl -X POST localhost:3000/api/v1/notes \
  -H "Authorization: Bearer <key>" -H "Content-Type: application/json" \
  -d '{"note":{"title":"From REST","body":"Same notes as the MCP tools"}}'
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
| `app/controllers/concerns/api_authentication.rb` | API key auth, rate limit and quota checks, limit headers, usage metering |
| `app/controllers/mcp_controller.rb` | Handles MCP JSON-RPC; meters calls by tool name |
| `app/controllers/api/v1/*` | Versioned REST API: notes and usage |
| `app/mcp/*_tool.rb` | MCP tool definitions |
| `app/models/api_key.rb` | Key issue, lookup, revoke and limit checks |
| `app/models/usage_event.rb` | Metered requests and usage summaries |
| `app/models/user.rb` | Users and legacy per-user tokens |
| `app/models/note.rb` | Notes, owned by a user |
| `lib/tasks/mcp.rake` | `mcp:key`, `mcp:keys`, `mcp:usage`, `mcp:revoke` (and legacy `mcp:token`) |
| `test/` | Model and integration tests (`bin/rails test`) |

## Adding a tool

1. Create a class in `app/mcp/` that subclasses `MCP::Tool`, with `description`, `input_schema` and `self.call(..., server_context:)`.
2. Query through `server_context[:user]` (for example `server_context[:user].notes`), never `Note.find`.
3. Add the class to `TOOLS` in `McpController`. It's metered automatically as `tools/call:<tool_name>`.

## Limitations

- No OAuth 2.1 flow (dynamic client registration, authorize and token endpoints), so hosted connectors can only be used with the dev-only fallback.
- Non-streaming transport (plain JSON responses), and a new MCP server is built per request.
- Usage is counted with database queries on each request. That's fine at this scale; a busy deployment would move the per-minute counter to Redis or Solid Cache and roll usage events up into daily totals.
- Keys are managed with rake tasks; there's no self-service UI or admin API for them yet.
