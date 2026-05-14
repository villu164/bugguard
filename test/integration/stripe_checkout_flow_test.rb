require "test_helper"

class StripeCheckoutFlowTest < ActionDispatch::IntegrationTest

  test "checkout_premium creates Stripe session and redirects" do
    # GET the form
    get billing_checkout_premium_path
    assert_response :success
    assert_includes response.body, "Premium Widget Access"

    # POST with email
    post billing_checkout_premium_path, params: { email: "test@example.com" }

    # Should redirect to Stripe checkout
    assert_response :redirect
    assert response.location.include?("checkout.stripe.com")
  end

  test "checkout_premium rejects blank email" do
    post billing_checkout_premium_path, params: { email: "" }
    assert_response :unprocessable_entity
  end
end
