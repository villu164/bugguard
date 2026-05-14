class StripeConfig
  def self.webhook_secret
    Rails.application.credentials.dig(:stripe, :webhook_secret)
  end

  def self.price_id
    Rails.application.credentials.dig(:stripe, :price_id)
  end

  def self.configured?
    webhook_secret.present? && price_id.present?
  end
end
