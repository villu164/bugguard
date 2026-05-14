require "test_helper"

class StripeConfigurationTest < ActionDispatch::IntegrationTest
  test "checkout page shows warning when stripe not configured" do
    StripeConfig.destroy_all
    get billing_checkout_premium_path
    assert_response :success
    body = response.body
    assert body.include?("Payment processing is not yet configured"), "Expected warning message not found in:\n#{body}"
  end

  test "home page exists without stripe config" do
    StripeConfig.destroy_all
    get root_path
    assert_response :success
  end

  test "login page exists without stripe config" do
    StripeConfig.destroy_all
    get new_session_path
    assert_response :success
  end
end
