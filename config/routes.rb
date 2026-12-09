Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  post "/mcp", to: "mcp#handle"

  namespace :api do
    namespace :v1 do
      resources :notes, only: %i[index show create]
      get "usage", to: "usage#show"
    end
  end
end
