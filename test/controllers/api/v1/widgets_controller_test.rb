require "test_helper"

class Api::V1::WidgetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      email_address: "widget_test@example.com",
      password: "secure_password"
    )
    @subscription = Subscription.create!(
      user: @user,
      stripe_subscription_id: "sub_test_widget",
      stripe_customer_id: "cus_test_widget",
      status: :active
    )
  end

  test "should get embed with subscription" do
    get api_v1_widgets_embed_url, params: { key: @user.id }
    assert_response :success
  end

  test "should get embed without subscription returns 403" do
    user = User.create!(
      email_address: "no_sub@example.com",
      password: "secure_password"
    )
    get api_v1_widgets_embed_url, params: { key: user.id }
    assert_response :forbidden
  end

  test "should post submit with subscription" do
    post api_v1_widgets_submit_url,
      params: {
        key: @user.id,
        submission: {
          title: "Test Bug",
          description: "Test description",
          reporter_email: "reporter@example.com"
        }
      }
    assert_response :success
  end

  test "should post submit without subscription returns 403" do
    user = User.create!(
      email_address: "no_sub_submit@example.com",
      password: "secure_password"
    )
    post api_v1_widgets_submit_url,
      params: {
        key: user.id,
        submission: {
          title: "Test Bug",
          description: "Test description",
          reporter_email: "reporter@example.com"
        }
      }
    assert_response :forbidden
  end
end
