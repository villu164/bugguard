require "test_helper"

class SubscriptionTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(
      email_address: "subscriber@example.com",
      password: "secure_password"
    )
  end

  test "subscription requires stripe_subscription_id" do
    subscription = Subscription.new(
      user: @user,
      stripe_customer_id: "cus_123",
      status: :active
    )
    assert_not subscription.valid?
    assert subscription.errors[:stripe_subscription_id].any?
  end

  test "active subscription is queryable" do
    active_sub = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_active_123",
      stripe_customer_id: "cus_active_123",
      status: :active
    )

    assert_equal [ active_sub ], Subscription.active
  end

  test "subscription active? method works" do
    subscription = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_test_123",
      stripe_customer_id: "cus_test_123",
      status: :active
    )

    assert subscription.active?

    subscription.update(status: :canceled)
    assert_not subscription.active?
  end

  test "user with active subscription has_active_subscription?" do
    subscription = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_test_456",
      stripe_customer_id: "cus_test_456",
      status: :active
    )

    assert @user.has_active_subscription?
  end

  test "user without subscription does not have_active_subscription?" do
    user = User.create!(
      email_address: "freeuser@example.com",
      password: "secure_password"
    )

    assert_not user.has_active_subscription?
  end

  test "past_due status is tracked separately" do
    past_due_sub = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_pastdue_123",
      stripe_customer_id: "cus_pastdue_123",
      status: :past_due
    )

    assert_equal [ past_due_sub ], Subscription.past_due
    assert_not past_due_sub.active?
  end
end
