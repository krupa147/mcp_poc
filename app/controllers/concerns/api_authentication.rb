# Authenticates requests with an API key (Authorization: Bearer mk_...), enforces
# the key's per-minute rate limit and monthly quota, and records a UsageEvent for
# every request that gets past those checks.
#
# Legacy per-user tokens (from `mcp:token`) still authenticate, but they have no
# limits and are not metered. Prefer API keys (`mcp:key`).
module ApiAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate!
    before_action :enforce_limits!
    around_action :meter_usage
  end

  private

  attr_reader :current_user, :current_api_key

  def authenticate!
    token = bearer_token
    if (@current_api_key = ApiKey.authenticate(token))
      @current_user = @current_api_key.user
    else
      @current_user = User.from_token(token)
      @current_user ||= dev_user if token.blank?
    end
    return if @current_user

    response.set_header("WWW-Authenticate", %(Bearer realm="#{auth_realm}"))
    render json: { error: "Invalid, revoked or missing API key" }, status: :unauthorized
  end

  def enforce_limits!
    return unless current_api_key

    now = Time.current
    limit = current_api_key.limit_exceeded(now)
    set_limit_headers(now)
    return unless limit

    response.set_header("Retry-After", limit[:retry_after].to_s)
    message = limit[:reason] == "rate_limited" ? "Rate limit exceeded" : "Monthly quota exceeded"
    render json: { error: message, reason: limit[:reason], retry_after: limit[:retry_after] },
           status: :too_many_requests
  end

  def meter_usage
    return yield unless current_api_key

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    status = nil
    begin
      yield
      status = response.status
    rescue StandardError
      status = 500
      raise
    ensure
      elapsed = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round
      record_usage(status || response.status, elapsed)
    end
  end

  def record_usage(status, duration_ms)
    current_api_key.usage_events.create!(endpoint: usage_endpoint, operation: usage_operation,
                                         status: status, duration_ms: duration_ms, created_at: Time.current)
    current_api_key.update_column(:last_used_at, Time.current)
  end

  def set_limit_headers(now)
    key = current_api_key
    used_minute = key.requests_in_last_minute(now)
    response.set_header("X-RateLimit-Limit", key.requests_per_minute.to_s)
    response.set_header("X-RateLimit-Remaining", [ key.requests_per_minute - used_minute - 1, 0 ].max.to_s)
    return unless key.monthly_quota

    response.set_header("X-Quota-Limit", key.monthly_quota.to_s)
    response.set_header("X-Quota-Remaining", [ key.monthly_quota - key.requests_this_month(now) - 1, 0 ].max.to_s)
  end

  # Overridden by controllers that know more about the operation (e.g. MCP tool names).
  def usage_endpoint
    controller_path
  end

  def usage_operation
    action_name
  end

  def auth_realm
    "api"
  end

  def bearer_token
    request.authorization.to_s.delete_prefix("Bearer ").strip
  end

  # DEV ONLY: when MCP_DEV_USER is set, requests with no token run as that user.
  # Lets a hosted MCP connector (which can't send a static bearer token) reach the
  # server through a tunnel. Never set this in production.
  def dev_user
    email = ENV["MCP_DEV_USER"]
    return if email.blank?

    User.find_or_create_by!(email: email)
  end
end
