require "test_helper"

class LoginTokenTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(
      email_address: "logintest@example.com",
      password: "secure_password"
    )
  end

  test "generate_for_user creates token with 24 hour expiry" do
    token = LoginToken.generate_for_user(@user)

    assert token.persisted?
    assert_equal @user, token.user
    assert_not_nil token.token
    assert token.expires_at > Time.current
    assert token.expires_at < 25.hours.from_now
  end

  test "token_valid? returns true for fresh token" do
    token = LoginToken.generate_for_user(@user)

    assert token.token_valid?
  end

  test "token_valid? returns false for expired token" do
    token = LoginToken.create!(
      user: @user,
      token: "expired_token",
      expires_at: 1.day.ago
    )

    assert_not token.token_valid?
  end

  test "token_valid? returns false for used token" do
    token = LoginToken.generate_for_user(@user)
    token.consume!

    assert_not token.token_valid?
  end

  test "consume! marks token as used" do
    token = LoginToken.generate_for_user(@user)

    assert_nil token.used_at
    token.consume!
    assert_not_nil token.used_at
  end

  test "used? returns true after consume" do
    token = LoginToken.generate_for_user(@user)

    assert_not token.used?
    token.consume!
    assert token.used?
  end

  test "token is unique" do
    token1 = LoginToken.generate_for_user(@user)
    token2 = LoginToken.generate_for_user(@user)

    assert_not_equal token1.token, token2.token
  end

  test "active scope returns non-expired, non-used tokens" do
    active_token = LoginToken.generate_for_user(@user)
    used_token = LoginToken.generate_for_user(@user)
    used_token.consume!
    expired_token = LoginToken.create!(
      user: @user,
      token: "expired",
      expires_at: 1.hour.ago
    )

    active_tokens = LoginToken.active
    assert active_tokens.include?(active_token)
    assert_not active_tokens.include?(used_token)
    assert_not active_tokens.include?(expired_token)
  end
end
