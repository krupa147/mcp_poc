require "test_helper"

class ApiKeyTest < ActiveSupport::TestCase
  test "issue! stores only a digest and authenticate finds the key" do
    key, raw = issue_key
    assert_match(/\Amk_[a-z0-9]{8}_[A-Za-z0-9]{32}\z/, raw)
    assert_equal ApiKey.digest(raw), key.key_digest
    assert_not_includes key.attributes.values.map(&:to_s), raw
    assert_equal key, ApiKey.authenticate(raw)
  end

  test "authenticate rejects revoked, unknown and non-key tokens" do
    key, raw = issue_key
    assert_nil ApiKey.authenticate("mk_nope_#{'x' * 32}")
    assert_nil ApiKey.authenticate("legacy-token")
    key.revoke!
    assert_nil ApiKey.authenticate(raw)
  end

  test "limit_exceeded reports rate limit, then quota" do
    key, = issue_key(requests_per_minute: 2, monthly_quota: 3)
    now = Time.current
    assert_nil key.limit_exceeded(now)

    2.times { key.usage_events.create!(endpoint: "mcp", status: 200, created_at: now - 10.seconds) }
    assert_equal "rate_limited", key.limit_exceeded(now)[:reason]
    assert_operator key.limit_exceeded(now)[:retry_after], :<=, 50

    later = now + 2.minutes
    key.usage_events.create!(endpoint: "mcp", status: 200, created_at: later - 5.minutes + 2.minutes)
    assert_equal "quota_exceeded", key.limit_exceeded(later)[:reason]
  end

  test "usage summary groups by endpoint and operation" do
    key, = issue_key
    key.usage_events.create!(endpoint: "mcp", operation: "tools/call:list_notes_tool", status: 200, created_at: Time.current)
    key.usage_events.create!(endpoint: "mcp", operation: "tools/call:list_notes_tool", status: 200, created_at: Time.current)
    key.usage_events.create!(endpoint: "api/v1/notes", operation: "show", status: 404, created_at: Time.current)

    summary = key.usage_events.summary(from: 1.hour.ago, to: Time.current)
    assert_equal 3, summary[:total]
    assert_equal 1, summary[:errors]
    assert_equal({ endpoint: "mcp", operation: "tools/call:list_notes_tool", count: 2 }, summary[:by_operation].first)
  end
end
