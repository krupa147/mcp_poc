namespace :mcp do
  desc "Legacy: create/rotate a per-user token (not metered): bin/rails 'mcp:token[you@example.com]'"
  task :token, [ :email ] => :environment do |_t, args|
    abort "Usage: bin/rails 'mcp:token[you@example.com]'" if args[:email].blank?

    token = User.generate_token!(args[:email])
    puts "Token for #{args[:email]} (shown once):"
    puts token
    puts "Note: per-user tokens are not rate-limited or metered. Prefer `mcp:key`."
  end

  desc "Issue an API key: bin/rails 'mcp:key[you@example.com,Claude Desktop,60,10000]' (per-minute limit and monthly quota optional)"
  task :key, %i[email name per_minute monthly_quota] => :environment do |_t, args|
    abort "Usage: bin/rails 'mcp:key[you@example.com,Key name,60,10000]'" if args[:email].blank? || args[:name].blank?

    user = User.find_or_create_by!(email: args[:email].strip.downcase)
    key, raw = ApiKey.issue!(
      user: user,
      name: args[:name],
      requests_per_minute: (args[:per_minute].presence || 60).to_i,
      monthly_quota: args[:monthly_quota].presence&.to_i
    )
    puts "API key '#{key.name}' for #{user.email} (shown once):"
    puts raw
    puts "Limits: #{key.requests_per_minute}/min, monthly quota #{key.monthly_quota || 'unlimited'}"
  end

  desc "List a user's API keys: bin/rails 'mcp:keys[you@example.com]'"
  task :keys, [ :email ] => :environment do |_t, args|
    user = User.find_by!(email: args[:email].to_s.strip.downcase)
    user.api_keys.order(:created_at).each do |k|
      status = k.revoked? ? "revoked" : "active"
      puts [ k.masked, k.name, status, "#{k.requests_per_minute}/min",
             "quota #{k.monthly_quota || 'unlimited'}", "used this month #{k.requests_this_month}",
             "last used #{k.last_used_at || 'never'}" ].join(" | ")
    end
  end

  desc "Revoke an API key by prefix: bin/rails 'mcp:revoke[abcd1234]'"
  task :revoke, [ :prefix ] => :environment do |_t, args|
    key = ApiKey.find_by!(prefix: args[:prefix].to_s.delete_prefix("#{ApiKey::PREFIX}_").split("_").first)
    key.revoke!
    puts "Revoked #{key.masked} (#{key.name})"
  end

  desc "Show this month's usage for a key: bin/rails 'mcp:usage[abcd1234]'"
  task :usage, [ :prefix ] => :environment do |_t, args|
    key = ApiKey.find_by!(prefix: args[:prefix].to_s.delete_prefix("#{ApiKey::PREFIX}_").split("_").first)
    summary = key.usage_events.summary(from: Time.current.beginning_of_month, to: Time.current)
    puts "#{key.masked} (#{key.name}): #{summary[:total]} requests this month, #{summary[:errors]} errors"
    summary[:by_operation].each { |row| puts "  #{row[:endpoint]} #{row[:operation]}: #{row[:count]}" }
  end
end
