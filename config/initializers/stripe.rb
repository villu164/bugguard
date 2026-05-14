Stripe.api_version = "2023-10-16"

# Load Stripe config with priority: ENV > DB > credentials
begin
  secret_key = ENV['STRIPE_SECRET_KEY'].presence

  unless secret_key
    if defined?(StripeConfig)
      config = StripeConfig.instance rescue nil
      secret_key = config&.secret_key
    end
  end

  unless secret_key
    creds = Rails.application.credentials
    secret_key = creds.dig(:stripe, :secret_key)
  end

  Stripe.api_key = secret_key if secret_key.present?
rescue => e
  Rails.logger.warn("Failed to configure Stripe: #{e.message}")
end
