module Api
  module V1
    class BaseController < ApplicationController
      include ApiAuthentication

      rescue_from ActiveRecord::RecordNotFound do
        render json: { error: "Not found" }, status: :not_found
      end

      rescue_from ActionController::ParameterMissing, ActiveRecord::RecordInvalid do |e|
        render json: { error: e.message }, status: :unprocessable_content
      end
    end
  end
end
