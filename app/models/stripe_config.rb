class StripeConfig < ApplicationRecord
  encrypts :public_key
  encrypts :secret_key
  encrypts :webhook_secret

  validates :public_key, :secret_key, :price_id, :webhook_secret, presence: true

  def self.instance
    # Priority: ENV > DB > credentials

    # Try to get from ENV first
    env_secret = ENV['STRIPE_WEBHOOK_SECRET'].presence
    env_product = ENV['STRIPE_PRODUCT_ID'].presence

    # If ENV vars are present, use them
    if env_secret.present? && env_product.present?
      return StripeConfigSnapshot.new(
        webhook_secret: env_secret,
        price_id: env_product
      )
    end

    # Try database next
    db_config = first
    if db_config.present?
      return db_config
    end

    # Try credentials last
    creds = Rails.application.credentials
    creds_secret = creds.dig(:stripe, :webhook_secret).presence
    creds_product = creds.dig(:stripe, :product_id).presence

    if creds_secret.blank? || creds_product.blank?
      raise "Stripe configuration missing. Set STRIPE_WEBHOOK_SECRET/STRIPE_PRODUCT_ID ENV vars or configure in credentials"
    end

    StripeConfigSnapshot.new(
      webhook_secret: creds_secret,
      price_id: creds_product
    )
  end

  def self.load_from_credentials!
    return if exists?

    creds = Rails.application.credentials
    webhook_secret = creds.dig(:stripe, :webhook_secret).presence
    product_id = creds.dig(:stripe, :product_id).presence

    return unless webhook_secret && product_id

    create!(
      public_key: creds.dig(:stripe, :public_key) || "pk_test",
      secret_key: creds.dig(:stripe, :secret_key) || "sk_test",
      price_id: product_id,
      webhook_secret: webhook_secret
    )
  end
end

class StripeConfigSnapshot
  attr_reader :webhook_secret, :price_id

  def initialize(webhook_secret:, price_id:)
    @webhook_secret = webhook_secret
    @price_id = price_id
  end

  def public_key
    "pk_test"
  end

  def secret_key
    "sk_test"
  end
end
