Rails.application.routes.draw do
  # Email preview in development
  if Rails.env.development?
    mount LetterOpenerWeb::Engine, at: "/letter_opener"

    # Dev admin for quick testing
    post "dev_admin/create_test_user", to: "dev_admin#create_test_user"
    post "dev_admin/create_test_subscription", to: "dev_admin#create_test_subscription"
    post "dev_admin/login_as", to: "dev_admin#login_as"
  end

  namespace :api do
    namespace :v1 do
      get "widgets/embed"
      post "widgets/submit"
      get "widgets/preview"
    end
  end

  post "webhooks/stripe", to: "stripe_webhooks#create"
  get "billing/checkout_premium"
  post "billing/checkout_premium"
  get "billing/checkout_success"
  get "billing/checkout_canceled"

  get "dashboards/show"
  get "home/index"
  resource :session
  resources :passwords, param: :token
  get "login/:token", to: "sessions#login_with_token", as: :login_with_token

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#index"
end
