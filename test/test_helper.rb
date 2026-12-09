ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    parallelize(workers: 1)

    def issue_key(email: "dev@example.com", **opts)
      user = User.find_or_create_by!(email: email)
      ApiKey.issue!(user: user, name: "test key", **opts)
    end

    def auth(raw)
      { "Authorization" => "Bearer #{raw}", "Content-Type" => "application/json" }
    end
  end
end
