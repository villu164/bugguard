require "test_helper"

class StripeWebhookJobTest < ActiveJob::TestCase
  setup do
    User.destroy_all
    Subscription.destroy_all
    StripeConfig.destroy_all

    @stripe_config = StripeConfig.create!(
      public_key: "pk_test",
      secret_key: "sk_test",
      price_id: "price_test",
      webhook_secret: "whsec_test"
    )
  end

  test "checkout.session.completed creates user and subscription" do
    event_type = "checkout.session.completed"
    event_data = {
      "id" => "cs_test_123",
      "customer" => "cus_test_456",
      "customer_email" => "user@example.com",
      "subscription" => "sub_test_789"
    }

    assert_difference "User.count" do
      assert_difference "Subscription.count" do
        assert_difference "LoginToken.count" do
          StripeWebhookJob.perform_now(event_type, event_data)
        end
      end
    end

    user = User.find_by(email_address: "user@example.com")
    assert_not_nil user
    assert_equal "cus_test_456", user.stripe_customer_id
    assert_equal "user@example.com", user.stripe_email

    subscription = user.subscription
    assert_not_nil subscription
    assert_equal "sub_test_789", subscription.stripe_subscription_id
    assert_equal "cus_test_456", subscription.stripe_customer_id
  end

  test "checkout.session.completed creates login token and sends email" do
    event_type = "checkout.session.completed"
    event_data = {
      "id" => "cs_test_123",
      "customer" => "cus_test_456",
      "customer_email" => "newuser@example.com",
      "subscription" => "sub_test_789"
    }

    assert_enqueued_with(job: ActionMailer::MailDeliveryJob) do
      StripeWebhookJob.perform_now(event_type, event_data)
    end

    user = User.find_by(email_address: "newuser@example.com")
    assert user.login_tokens.active.exists?
  end

  test "customer.subscription.updated updates subscription status and periods" do
    user = User.create!(
      email_address: "user@example.com",
      password: "secure_password",
      stripe_customer_id: "cus_test_456"
    )

    subscription = Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_test_789",
      stripe_customer_id: "cus_test_456",
      status: :active,
      current_period_start: 30.days.ago,
      current_period_end: 30.days.from_now
    )

    event_type = "customer.subscription.updated"
    current_time = Time.now.to_i
    event_data = {
      "id" => "sub_test_789",
      "customer" => "cus_test_456",
      "status" => "past_due",
      "current_period_start" => current_time,
      "current_period_end" => (current_time + 30.days.to_i)
    }

    StripeWebhookJob.perform_now(event_type, event_data)

    subscription.reload
    assert_equal "past_due", subscription.status
  end

  test "customer.subscription.deleted marks subscription as canceled" do
    user = User.create!(
      email_address: "user@example.com",
      password: "secure_password",
      stripe_customer_id: "cus_test_456"
    )

    subscription = Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_test_789",
      stripe_customer_id: "cus_test_456",
      status: :active,
      current_period_start: 30.days.ago,
      current_period_end: 30.days.from_now
    )

    event_type = "customer.subscription.deleted"
    event_data = {
      "id" => "sub_test_789",
      "customer" => "cus_test_456",
      "status" => "canceled"
    }

    StripeWebhookJob.perform_now(event_type, event_data)

    subscription.reload
    assert_equal "canceled", subscription.status
  end

  test "handles missing subscription for subscription.updated gracefully" do
    event_type = "customer.subscription.updated"
    event_data = {
      "id" => "sub_nonexistent",
      "customer" => "cus_nonexistent",
      "status" => "active"
    }

    # Should not raise, should handle gracefully
    assert_nothing_raised do
      StripeWebhookJob.perform_now(event_type, event_data)
    end
  end

  test "handles unknown event type gracefully" do
    event_type = "unknown.event.type"
    event_data = { "id" => "evt_123" }

    # Should not raise, should handle gracefully
    assert_nothing_raised do
      StripeWebhookJob.perform_now(event_type, event_data)
    end
  end
end
