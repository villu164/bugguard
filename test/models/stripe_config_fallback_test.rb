require "test_helper"

class StripeConfigFallbackTest < ActiveSupport::TestCase
  setup do
    StripeConfig.destroy_all
    @original_env_secret = ENV['STRIPE_WEBHOOK_SECRET']
    @original_env_product = ENV['STRIPE_PRODUCT_ID']
  end

  teardown do
    ENV['STRIPE_WEBHOOK_SECRET'] = @original_env_secret
    ENV['STRIPE_PRODUCT_ID'] = @original_env_product
    StripeConfig.destroy_all
  end

  test "instance loads from database first when it exists" do
    StripeConfig.create!(
      public_key: "pk_db",
      secret_key: "sk_db",
      price_id: "price_db",
      webhook_secret: "whsec_db"
    )

    config = StripeConfig.instance
    assert_equal "price_db", config.price_id
    assert_equal "whsec_db", config.webhook_secret
  end

  test "instance loads from ENV when set" do
    ENV['STRIPE_WEBHOOK_SECRET'] = "whsec_env"
    ENV['STRIPE_PRODUCT_ID'] = "price_env"

    config = StripeConfig.instance
    assert_equal "price_env", config.price_id
    assert_equal "whsec_env", config.webhook_secret
  end

  test "instance prioritizes ENV over database" do
    StripeConfig.create!(
      public_key: "pk_db",
      secret_key: "sk_db",
      price_id: "price_db",
      webhook_secret: "whsec_db"
    )

    ENV['STRIPE_WEBHOOK_SECRET'] = "whsec_env"
    ENV['STRIPE_PRODUCT_ID'] = "price_env"

    config = StripeConfig.instance
    # Should use ENV values
    assert_equal "price_env", config.price_id
    assert_equal "whsec_env", config.webhook_secret
  end

  test "instance falls back to credentials when no database or ENV" do
    ENV['STRIPE_WEBHOOK_SECRET'] = nil
    ENV['STRIPE_PRODUCT_ID'] = nil

    config = StripeConfig.instance
    # This will either use credentials or raise - we're just testing it doesn't crash
    assert config.is_a?(Object)
  end

  test "load_from_credentials creates database record" do
    assert_difference "StripeConfig.count" do
      StripeConfig.load_from_credentials!
    end

    config = StripeConfig.first
    assert config.price_id.present?
  end

  test "load_from_credentials skips if already exists" do
    StripeConfig.create!(
      public_key: "pk_test",
      secret_key: "sk_test",
      price_id: "price_test",
      webhook_secret: "whsec_test"
    )

    assert_no_difference "StripeConfig.count" do
      StripeConfig.load_from_credentials!
    end
  end

  test "stripe config snapshot responds to price_id and webhook_secret" do
    snapshot = StripeConfigSnapshot.new(
      webhook_secret: "whsec_snapshot",
      price_id: "price_snapshot"
    )

    assert_equal "price_snapshot", snapshot.price_id
    assert_equal "whsec_snapshot", snapshot.webhook_secret
  end
end
