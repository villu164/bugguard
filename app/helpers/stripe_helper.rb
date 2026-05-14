module StripeHelper
  def stripe_configured?
    StripeConfig.configured?
  end

  def stripe_webhooks_configured?
    StripeConfig.webhook_secret.present?
  end
end
