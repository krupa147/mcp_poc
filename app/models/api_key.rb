# A per-client API key. Each key has its own rate limit and monthly quota,
# and every request made with it is recorded as a UsageEvent.
#
# Keys look like "mk_<prefix>_<secret>". Only the SHA256 digest of the whole key
# is stored; the prefix is kept in clear so a key can be identified (in logs, in
# `mcp:keys`, when revoking) without revealing it.
class ApiKey < ApplicationRecord
  PREFIX = "mk".freeze

  belongs_to :user
  has_many :usage_events, dependent: :delete_all

  validates :name, presence: true
  validates :requests_per_minute, numericality: { only_integer: true, greater_than: 0 }
  validates :monthly_quota, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :active, -> { where(revoked_at: nil) }

  # Creates a key and returns [api_key, raw_key]. The raw key is only available here.
  def self.issue!(user:, name:, requests_per_minute: 60, monthly_quota: nil)
    prefix = SecureRandom.alphanumeric(8).downcase
    raw = "#{PREFIX}_#{prefix}_#{SecureRandom.alphanumeric(32)}"
    key = create!(user: user, name: name, prefix: prefix, key_digest: digest(raw),
                  requests_per_minute: requests_per_minute, monthly_quota: monthly_quota)
    [ key, raw ]
  end

  def self.authenticate(raw)
    return if raw.blank? || !raw.start_with?("#{PREFIX}_")

    active.find_by(key_digest: digest(raw))
  end

  def self.digest(raw)
    Digest::SHA256.hexdigest(raw)
  end

  def revoke!
    update!(revoked_at: Time.current)
  end

  def revoked?
    revoked_at.present?
  end

  def requests_in_last_minute(now = Time.current)
    usage_events.where(created_at: (now - 1.minute)..now).count
  end

  def requests_this_month(now = Time.current)
    usage_events.where(created_at: now.beginning_of_month..now).count
  end

  # Returns nil when the request may proceed, or a Hash describing why not.
  def limit_exceeded(now = Time.current)
    if requests_in_last_minute(now) >= requests_per_minute
      oldest = usage_events.where(created_at: (now - 1.minute)..now).minimum(:created_at)
      return { reason: "rate_limited", retry_after: [ (oldest + 1.minute - now).ceil, 1 ].max }
    end

    if monthly_quota && requests_this_month(now) >= monthly_quota
      return { reason: "quota_exceeded", retry_after: (now.next_month.beginning_of_month - now).ceil }
    end

    nil
  end

  def masked
    "#{PREFIX}_#{prefix}_…"
  end
end
