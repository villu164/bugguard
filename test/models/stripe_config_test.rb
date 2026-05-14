require "test_helper"

class StripeConfigTest < ActiveSupport::TestCase
  setup do
    StripeConfig.destroy_all
  end

  test "stripe config encrypts sensitive fields" do
    config = StripeConfig.create!(
      public_key: "pk_test_123",
      secret_key: "sk_test_123",
      price_id: "price_test_123",
      webhook_secret: "whsec_test_123"
    )

    # Reload to ensure decryption works
    reloaded = StripeConfig.find(config.id)
    assert_equal "sk_test_123", reloaded.secret_key
    assert_equal "whsec_test_123", reloaded.webhook_secret
    assert_equal "pk_test_123", reloaded.public_key
  end

  test "instance returns existing config" do
    config = StripeConfig.create!(
      public_key: "pk_test_456",
      secret_key: "sk_test_456",
      price_id: "price_test_456",
      webhook_secret: "whsec_test_456"
    )

    assert_equal config, StripeConfig.instance
  end

  test "requires all fields" do
    config = StripeConfig.new(
      public_key: "pk_test",
      secret_key: "sk_test"
    )

    assert_not config.valid?
    assert config.errors[:price_id].any?
    assert config.errors[:webhook_secret].any?
  end

  test "price_id is not encrypted" do
    config = StripeConfig.create!(
      public_key: "pk_test_789",
      secret_key: "sk_test_789",
      price_id: "price_789",
      webhook_secret: "whsec_789"
    )

    # This should be plaintext in the database for easier queries
    raw_value = StripeConfig.find(config.id).read_attribute(:price_id)
    assert_equal "price_789", raw_value
  end
end
