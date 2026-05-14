require "test_helper"

class StripeWebhookLoggingTest < ActionDispatch::IntegrationTest
  setup do
    StripeConfig.destroy_all
    WebhookLog.destroy_all
    @stripe_config = StripeConfig.create!(
      public_key: "pk_test_webhook",
      secret_key: "sk_test_webhook",
      price_id: "price_test_webhook",
      webhook_secret: "whsec_test_webhook"
    )
  end

  test "webhook endpoint logs valid webhook" do
    event_payload = {
      id: "evt_test_123",
      type: "checkout.session.completed",
      data: {
        object: {
          id: "cs_test_123",
          customer: "cus_test_456",
          customer_email: "user@example.com",
          subscription: "sub_test_789"
        }
      }
    }

    payload = event_payload.to_json
    timestamp = Time.now.to_i
    signed_content = "#{timestamp}.#{payload}"
    signature = OpenSSL::HMAC.hexdigest("sha256", @stripe_config.webhook_secret, signed_content)
    sig_header = "t=#{timestamp},v1=#{signature}"

    assert_difference "WebhookLog.count" do
      post "/webhooks/stripe",
        params: payload,
        headers: {
          "Stripe-Signature" => sig_header,
          "Content-Type" => "application/json"
        }
    end

    assert_response :ok
    webhook_log = WebhookLog.last
    assert_equal "checkout.session.completed", webhook_log.event_type, "Error: #{webhook_log.error_message}" if webhook_log.error_message
    assert_equal "evt_test_123", webhook_log.stripe_event_id
    assert_equal "success", webhook_log.status
    assert webhook_log.payload.present?
  end

  test "webhook endpoint logs failed signature verification" do
    event_payload = {
      id: "evt_test_456",
      type: "checkout.session.completed",
      data: {
        object: {
          id: "cs_test_123",
          customer: "cus_test_456",
          customer_email: "user@example.com",
          subscription: "sub_test_789"
        }
      }
    }

    payload = event_payload.to_json

    assert_difference "WebhookLog.count" do
      post "/webhooks/stripe",
        params: payload,
        headers: {
          "Stripe-Signature" => "invalid_signature",
          "Content-Type" => "application/json"
        }
    end

    webhook_log = WebhookLog.last
    assert_equal "checkout.session.completed", webhook_log.event_type
    assert_equal "failed", webhook_log.status
    assert webhook_log.error_message.present?
  end

  test "webhook logs payload even on signature failure" do
    event_payload = {
      id: "evt_test_789",
      type: "customer.subscription.updated",
      data: {
        object: {
          id: "sub_test_456",
          customer: "cus_test_789",
          status: "active"
        }
      }
    }

    payload = event_payload.to_json

    assert_difference "WebhookLog.count" do
      post "/webhooks/stripe",
        params: payload,
        headers: {
          "Stripe-Signature" => "invalid",
          "Content-Type" => "application/json"
        }
    end

    webhook_log = WebhookLog.last
    assert_equal "customer.subscription.updated", webhook_log.event_type
    assert_equal "failed", webhook_log.status
  end
end
