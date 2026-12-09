# One metered request made with an ApiKey: which endpoint, which operation
# (MCP method/tool or REST action), the response status and how long it took.
class UsageEvent < ApplicationRecord
  belongs_to :api_key

  validates :endpoint, :status, presence: true

  scope :between, ->(from, to) { where(created_at: from..to) }

  # Summary for one key over a period: totals, error count and a per-operation breakdown.
  def self.summary(from:, to:)
    events = between(from, to)
    {
      total: events.count,
      errors: events.where(status: 400..).count,
      by_operation: events.group(:endpoint, :operation).count
                          .map { |(endpoint, op), count| { endpoint: endpoint, operation: op, count: count } }
                          .sort_by { |row| -row[:count] }
    }
  end
end
