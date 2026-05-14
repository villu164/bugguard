require "test_helper"

class StripePaymentFlowTest < ActionDispatch::IntegrationTest
  setup do
    @stripe_config = StripeConfig.create!(
      public_key: "pk_test_123",
      secret_key: "sk_test_123",
      price_id: "price_test_123",
      webhook_secret: "whsec_test_123"
    )
    Stripe.api_key = "sk_test_123"
  end

  test "widget embed endpoint returns 403 without subscription" do
    user = User.create!(
      email_address: "freeuser@example.com",
      password: "secure_password_123"
    )

    get api_v1_widgets_embed_path, params: { key: user.id }
    assert_response :forbidden
    assert_match /subscription required/i, response.body
  end

  test "widget embed endpoint succeeds with subscription" do
    user = User.create!(
      email_address: "subscriber@example.com",
      password: "secure_password_123"
    )
    Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_test_456",
      stripe_customer_id: "cus_test_456",
      status: :active
    )

    get api_v1_widgets_embed_path, params: { key: user.id }
    assert_response :success
  end

  test "widget submission blocked without subscription" do
    user = User.create!(
      email_address: "freesubmitter@example.com",
      password: "secure_password_123"
    )

    post api_v1_widgets_submit_path,
      params: {
        key: user.id,
        submission: {
          title: "Test Vulnerability",
          description: "Test description",
          reporter_email: "reporter@example.com"
        }
      }

    assert_response :forbidden
    assert_match /subscription required/i, response.body
  end

  test "widget submission succeeds with subscription" do
    user = User.create!(
      email_address: "paidsubmitter@example.com",
      password: "secure_password_123"
    )
    Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_test_789",
      stripe_customer_id: "cus_test_789",
      status: :active
    )

    post api_v1_widgets_submit_path,
      params: {
        key: user.id,
        submission: {
          title: "XSS Vulnerability",
          description: "Found XSS in search",
          reporter_email: "security@example.com"
        }
      }

    assert_response :success
    assert_match /success/, response.body
    assert_equal 1, user.submissions.count
  end

  test "canceled subscription prevents widget access" do
    user = User.create!(
      email_address: "canceleduser@example.com",
      password: "secure_password_123"
    )
    Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_test_canceled",
      stripe_customer_id: "cus_test_canceled",
      status: :canceled
    )

    get api_v1_widgets_embed_path, params: { key: user.id }
    assert_response :forbidden
  end
end
