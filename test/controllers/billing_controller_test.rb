require "test_helper"

class BillingControllerTest < ActionDispatch::IntegrationTest
  test "should get checkout_form_access" do
    get billing_checkout_form_access_url
    assert_response :success
  end

  test "should get checkout_premium" do
    get billing_checkout_premium_url
    assert_response :success
  end
end
