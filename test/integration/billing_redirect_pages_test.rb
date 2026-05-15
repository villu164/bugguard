require "test_helper"

class BillingRedirectPagesTest < ActionDispatch::IntegrationTest
  setup do
    stub_stripe_checkout_session_retrieve(session_id: "cs_valid_123", email: "test@example.com")
  end

  test "checkout_success with no session_id redirects to home" do
    get billing_checkout_success_path
    assert_response :redirect
    assert response.location.include?("/")
  end

  test "checkout_success with invalid session_id redirects to home on Stripe error" do
    stub_request(:get, "https://api.stripe.com/v1/checkout/sessions/cs_invalid_123").
      to_return(status: 400, body: { error: { message: "Not found" } }.to_json)

    get billing_checkout_success_path(session_id: "cs_invalid_123")
    assert_response :redirect
    assert response.location.include?("/")
  end

  test "checkout_canceled page loads with retry option" do
    get billing_checkout_canceled_path
    assert_response :success
    assert_includes response.body, "Checkout Canceled"
    assert_includes response.body, "Try Again"
  end

  test "checkout_premium form disables turbo for full redirect" do
    get billing_checkout_premium_path
    assert_response :success
    assert_includes response.body, 'data-turbo="false"'
  end
end
