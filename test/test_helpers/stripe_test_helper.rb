module StripeTestHelper
  def stub_stripe_checkout_session_create(email: "test@example.com", session_id: "cs_test_session_123")
    stub_request(:post, "https://api.stripe.com/v1/checkout/sessions").
      to_return(
        status: 200,
        body: {
          id: session_id,
          url: "https://checkout.stripe.com/pay/#{session_id}",
          customer_email: email,
          payment_status: "unpaid",
          status: "open"
        }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def stub_stripe_checkout_session_retrieve(session_id: "cs_test_session_123", email: "test@example.com", subscription_id: "sub_test_123")
    stub_request(:get, "https://api.stripe.com/v1/checkout/sessions/#{session_id}").
      to_return(
        status: 200,
        body: {
          id: session_id,
          customer_email: email,
          subscription: subscription_id,
          payment_status: "paid",
          status: "complete"
        }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def stub_stripe_subscription_retrieve(subscription_id: "sub_test_123", customer_id: "cus_test_123", status: "active")
    stub_request(:get, "https://api.stripe.com/v1/subscriptions/#{subscription_id}").
      to_return(
        status: 200,
        body: {
          id: subscription_id,
          customer: customer_id,
          status: status,
          current_period_start: Time.now.to_i,
          current_period_end: 30.days.from_now.to_i
        }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end
end
