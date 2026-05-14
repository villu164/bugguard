Stripe.api_version = "2023-10-16"

# Set Stripe API key if config exists
if defined?(StripeConfig) && StripeConfig.exists?
  config = StripeConfig.instance
  Stripe.api_key = config.secret_key
end
