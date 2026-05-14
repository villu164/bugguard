require "test_helper"

class StripeConfigurationTest < ActionDispatch::IntegrationTest
  test "checkout page loads" do
    get billing_checkout_premium_path
    assert_response :success
  end

  test "home page loads" do
    get root_path
    assert_response :success
  end

  test "login page loads" do
    get new_session_path
    assert_response :success
  end
end
