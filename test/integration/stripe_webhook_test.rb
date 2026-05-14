require "test_helper"

class StripeWebhookTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      email_address: "webhook_test@example.com",
      password: "secure_password",
      stripe_customer_id: "cus_test_webhook"
    )

    StripeConfig.destroy_all
    @stripe_config = StripeConfig.create!(
      public_key: "pk_test_webhook",
      secret_key: "sk_test_webhook",
      price_id: "price_test_webhook",
      webhook_secret: "whsec_test_webhook"
    )
  end

  test "webhook returns 400 for invalid signature" do
    payload = { type: "checkout.session.completed" }.to_json

    post "/webhooks/stripe",
      params: payload,
      headers: {
        "Stripe-Signature" => "invalid_signature",
        "Content-Type" => "application/json"
      }

    assert_response :bad_request
    assert_includes response.body, "Invalid signature"
  end

  test "webhook returns 400 for invalid json" do
    post "/webhooks/stripe",
      params: "invalid json",
      headers: {
        "Stripe-Signature" => "test",
        "Content-Type" => "application/json"
      }

    assert_response :bad_request
  end

  test "webhook enqueues background job for checkout completed" do
    event_payload = {
      id: "evt_1_test",
      type: "checkout.session.completed",
      data: {
        object: {
          id: "cs_test_123",
          customer: @user.stripe_customer_id,
          customer_email: @user.email_address,
          subscription: "sub_test_123"
        }
      }
    }

    # Mock Stripe webhook signature
    payload = event_payload.to_json
    timestamp = Time.now.to_i
    signed_content = "#{timestamp}.#{payload}"
    signature = OpenSSL::HMAC.hexdigest("sha256", @stripe_config.webhook_secret, signed_content)
    sig_header = "t=#{timestamp},v1=#{signature}"

    assert_enqueued_with(job: StripeWebhookJob) do
      post "/webhooks/stripe",
        params: payload,
        headers: {
          "Stripe-Signature" => sig_header,
          "Content-Type" => "application/json"
        }
    end

    assert_response :ok
  end

  test "webhook processes subscription update" do
    @subscription = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_existing_123",
      stripe_customer_id: @user.stripe_customer_id,
      status: :active
    )

    event_payload = {
      id: "evt_2_test",
      type: "customer.subscription.updated",
      data: {
        object: {
          id: "sub_existing_123",
          customer: @user.stripe_customer_id,
          status: "past_due",
          current_period_start: Time.now.to_i,
          current_period_end: 30.days.from_now.to_i
        }
      }
    }

    payload = event_payload.to_json
    timestamp = Time.now.to_i
    signed_content = "#{timestamp}.#{payload}"
    signature = OpenSSL::HMAC.hexdigest("sha256", @stripe_config.webhook_secret, signed_content)
    sig_header = "t=#{timestamp},v1=#{signature}"

    post "/webhooks/stripe",
      params: payload,
      headers: {
        "Stripe-Signature" => sig_header,
        "Content-Type" => "application/json"
      }

    assert_response :ok
  end

  test "webhook survives unexpected errors" do
    # Send invalid event structure
    event_payload = {
      id: "evt_3_test",
      type: "unknown.event.type",
      data: {
        object: {}
      }
    }

    payload = event_payload.to_json
    timestamp = Time.now.to_i
    signed_content = "#{timestamp}.#{payload}"
    signature = OpenSSL::HMAC.hexdigest("sha256", @stripe_config.webhook_secret, signed_content)
    sig_header = "t=#{timestamp},v1=#{signature}"

    post "/webhooks/stripe",
      params: payload,
      headers: {
        "Stripe-Signature" => sig_header,
        "Content-Type" => "application/json"
      }

    # Should still return 200
    assert_response :ok
    assert_includes response.body, "success"
  end
end
