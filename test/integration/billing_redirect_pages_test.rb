require "test_helper"

class BillingRedirectPagesTest < ActionDispatch::IntegrationTest
  test "checkout_success with no session_id redirects to home" do
    get billing_checkout_success_path
    assert_response :redirect
    assert response.location.include?("/")
  end

  test "checkout_success with invalid session_id redirects to home on Stripe error" do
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
