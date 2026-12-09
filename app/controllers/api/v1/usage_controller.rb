module Api
  module V1
    # Usage for the calling API key: limits, what's left, and a per-operation
    # breakdown for the current month (or ?from=YYYY-MM-DD&to=YYYY-MM-DD).
    class UsageController < BaseController
      def show
        key = current_api_key
        return render(json: { error: "Usage is only available for API keys" }, status: :forbidden) unless key

        from, to = period
        render json: {
          key: { name: key.name, prefix: key.masked, last_used_at: key.last_used_at },
          limits: {
            requests_per_minute: key.requests_per_minute,
            monthly_quota: key.monthly_quota,
            used_this_month: key.requests_this_month,
            remaining_this_month: key.monthly_quota && [ key.monthly_quota - key.requests_this_month, 0 ].max
          },
          period: { from: from.iso8601, to: to.iso8601 },
          usage: key.usage_events.summary(from: from, to: to)
        }
      end

      private

      def period
        now = Time.current
        from = params[:from].present? ? Time.zone.parse(params[:from]).beginning_of_day : now.beginning_of_month
        to = params[:to].present? ? Time.zone.parse(params[:to]).end_of_day : now
        raise ActionController::BadRequest if from.nil? || to.nil? || from > to

        [ from, to ]
      rescue ArgumentError
        raise ActionController::BadRequest
      end
    end
  end
end
