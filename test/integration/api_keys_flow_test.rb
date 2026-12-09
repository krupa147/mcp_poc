require "test_helper"

class ApiKeysFlowTest < ActionDispatch::IntegrationTest
  def mcp_call(raw, tool, args = {})
    body = { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name: tool, arguments: args } }
    post "/mcp", params: body.to_json, headers: auth(raw)
  end

  test "MCP request with an API key is served and metered with the tool name" do
    key, raw = issue_key(monthly_quota: 100)
    mcp_call(raw, "create_note_tool", { title: "Hello" })

    assert_response :success
    assert_match "Created note", response.body
    assert_equal "60", response.headers["X-RateLimit-Limit"]
    assert_equal "99", response.headers["X-Quota-Remaining"]

    event = key.usage_events.last
    assert_equal "mcp", event.endpoint
    assert_equal "tools/call:create_note_tool", event.operation
    assert_equal 200, event.status
    assert_not_nil key.reload.last_used_at
  end

  test "missing or revoked key is rejected with 401" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Content-Type" => "application/json" }
    assert_response :unauthorized
    assert_equal 'Bearer realm="mcp"', response.headers["WWW-Authenticate"]

    key, raw = issue_key
    key.revoke!
    get "/api/v1/notes", headers: auth(raw)
    assert_response :unauthorized
  end

  test "rate limit returns 429 with Retry-After and is not metered" do
    key, raw = issue_key(requests_per_minute: 2)
    2.times { get "/api/v1/notes", headers: auth(raw) }
    assert_response :success

    get "/api/v1/notes", headers: auth(raw)
    assert_response :too_many_requests
    assert_equal "rate_limited", response.parsed_body["reason"]
    assert response.headers["Retry-After"].to_i.positive?
    assert_equal 2, key.usage_events.count
  end

  test "monthly quota returns 429 quota_exceeded" do
    _key, raw = issue_key(monthly_quota: 1)
    get "/api/v1/notes", headers: auth(raw)
    assert_response :success
    get "/api/v1/notes", headers: auth(raw)
    assert_response :too_many_requests
    assert_equal "quota_exceeded", response.parsed_body["reason"]
  end

  test "REST notes are scoped to the key's user" do
    _key, raw = issue_key(email: "a@example.com")
    other = User.create!(email: "b@example.com")
    theirs = other.notes.create!(title: "Not yours")

    post "/api/v1/notes", params: { note: { title: "Mine", body: "x" } }.to_json, headers: auth(raw)
    assert_response :created
    mine = response.parsed_body.dig("data", "id")

    get "/api/v1/notes", headers: auth(raw)
    assert_equal [ "Mine" ], response.parsed_body["data"].map { |n| n["title"] }

    get "/api/v1/notes/#{mine}", headers: auth(raw)
    assert_response :success
    get "/api/v1/notes/#{theirs.id}", headers: auth(raw)
    assert_response :not_found
  end

  test "usage endpoint reports limits and per-operation counts for the calling key" do
    _key, raw = issue_key(monthly_quota: 50)
    mcp_call(raw, "list_notes_tool")
    get "/api/v1/notes", headers: auth(raw)

    get "/api/v1/usage", headers: auth(raw)
    assert_response :success
    body = response.parsed_body
    assert_equal 50, body.dig("limits", "monthly_quota")
    assert_equal 2, body.dig("usage", "total")
    ops = body.dig("usage", "by_operation").map { |r| r["operation"] }
    assert_includes ops, "tools/call:list_notes_tool"
    assert_includes ops, "index"
  end

  test "legacy per-user token still works but is not metered" do
    token = User.generate_token!("legacy@example.com")
    get "/api/v1/notes", headers: auth(token)
    assert_response :success
    assert_equal 0, UsageEvent.count

    get "/api/v1/usage", headers: auth(token)
    assert_response :forbidden
  end
end
