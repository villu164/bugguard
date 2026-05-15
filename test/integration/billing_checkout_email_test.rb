require "test_helper"

class BillingCheckoutEmailTest < ActionDispatch::IntegrationTest
  setup do
    User.destroy_all
    ActionMailer::Base.deliveries.clear
    stub_stripe_checkout_session_retrieve(session_id: "cs_existing_1", email: "existing@example.com")
    stub_stripe_checkout_session_retrieve(session_id: "cs_existing_2", email: "existing@example.com")
  end

  test "checkout_success sends email only once via webhook, not from controller" do
    # Simulate webhook creating user and sending email
    event_type = "checkout.session.completed"
    event_data = {
      "id" => "cs_test",
      "customer" => "cus_test",
      "customer_email" => "webhook@example.com",
      "subscription" => "sub_test"
    }

    # Clear deliveries to verify webhook sends email
    ActionMailer::Base.deliveries.clear

    StripeWebhookJob.perform_now(event_type, event_data)

    # Email should be sent by webhook
    assert_equal 1, ActionMailer::Base.deliveries.count
    user = User.find_by(email_address: "webhook@example.com")
    assert_not_nil user
  end

  test "revisiting checkout_success does not send duplicate emails" do
    # User already exists from webhook
    user = User.create!(
      email_address: "existing@example.com",
      password: "secure_password",
      stripe_customer_id: "cus_123",
      stripe_email: "existing@example.com"
    )

    Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_123",
      stripe_customer_id: "cus_123",
      status: :active
    )

    # Clear deliveries
    ActionMailer::Base.deliveries.clear

    # Visit checkout_success multiple times
    get billing_checkout_success_path(session_id: "cs_existing_1")
    assert_response :success

    get billing_checkout_success_path(session_id: "cs_existing_2")
    assert_response :success

    # No emails should be sent from controller
    assert_equal 0, ActionMailer::Base.deliveries.count
  end

  test "dashboard has logout button" do
    user = User.create!(
      email_address: "dashboard@example.com",
      password: "secure_password"
    )

    post session_path, params: {
      email_address: "dashboard@example.com",
      password: "secure_password"
    }

    get dashboards_show_path
    assert_response :success
    assert_includes response.body, "Log out"
  end
end
