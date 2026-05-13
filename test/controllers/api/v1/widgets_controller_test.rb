require "test_helper"

class Api::V1::WidgetsControllerTest < ActionDispatch::IntegrationTest
  test "should get embed" do
    get api_v1_widgets_embed_url
    assert_response :success
  end

  test "should get submit" do
    get api_v1_widgets_submit_url
    assert_response :success
  end
end
