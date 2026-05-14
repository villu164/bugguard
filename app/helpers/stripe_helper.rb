module StripeHelper
  def stripe_configured?
    begin
      config = StripeConfig.instance
      config.price_id.present?
    rescue => e
      false
    end
  end

  def stripe_webhooks_configured?
    begin
      config = StripeConfig.instance
      config.webhook_secret.present?
    rescue => e
      false
    end
  end
end
