class DevAdminController < ApplicationController
  before_action :require_development

  def create_test_user
    email = params[:email] || "testuser#{rand(10000)}@example.com"
    password = "TestPassword123!"

    user = User.create!(
      email_address: email,
      password: password
    )

    if params[:with_subscription]
      Subscription.create!(
        user: user,
        stripe_subscription_id: "sub_dev_#{rand(100000)}",
        stripe_customer_id: "cus_dev_#{rand(100000)}",
        status: :active,
        current_period_start: Time.current,
        current_period_end: 1.month.from_now
      )
    end

    redirect_to root_path, notice: "Test user created: #{email} / #{password}"
  end

  def create_test_subscription
    user = User.find_by(email_address: params[:email])
    return redirect_to root_path, alert: "User not found" unless user

    Subscription.create!(
      user: user,
      stripe_subscription_id: "sub_dev_#{rand(100000)}",
      stripe_customer_id: "cus_dev_#{rand(100000)}",
      status: :active,
      current_period_start: Time.current,
      current_period_end: 1.month.from_now
    )

    redirect_to root_path, notice: "Subscription added to #{user.email_address}"
  end

  def login_as
    user = User.find_by(email_address: params[:email])
    return redirect_to root_path, alert: "User not found" unless user

    login user
    redirect_to root_path, notice: "Logged in as #{user.email_address}"
  end

  private

  def require_development
    return if Rails.env.development?
    redirect_to root_path, alert: "Not available in #{Rails.env}"
  end
end
