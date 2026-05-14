require "test_helper"

class BillingControllerTest < ActionDispatch::IntegrationTest
  test "should show checkout_canceled page" do
    get billing_checkout_canceled_path
    assert_response :success
  end
end
