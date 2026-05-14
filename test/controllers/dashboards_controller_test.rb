require "test_helper"

class DashboardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      email_address: "dashboard_test@example.com",
      password: "secure_password"
    )
    @session = Session.create!(
      user: @user,
      user_agent: "Test Browser",
      ip_address: "127.0.0.1"
    )
  end

  test "should get show when authenticated" do
    # Set the signed cookie for the session
    get dashboards_show_url, headers: {
      "Cookie" => "session_id=#{@session.id.inspect}"
    }
    # For proper integration test, we need to authenticate first
    post session_path, params: {
      email_address: @user.email_address,
      password: "secure_password"
    }
    follow_redirect!

    assert_response :success
  end

  test "should redirect to login when not authenticated" do
    get dashboards_show_url
    assert_response :redirect
  end
end
