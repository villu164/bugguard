module StripeHelper
  def stripe_configured?
    return false unless StripeConfig.exists?
    begin
      config = StripeConfig.instance
      config.price_id.present?
    rescue => e
      false
    end
  end

  def stripe_webhooks_configured?
    return false unless StripeConfig.exists?
    begin
      config = StripeConfig.instance
      config.webhook_secret.present?
    rescue => e
      false
    end
  end
end
