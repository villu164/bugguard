class UserMailer < ApplicationMailer
  def login_link(user, login_token)
    @user = user
    @login_url = "#{root_url}login/#{login_token.token}"
    mail subject: "Your BugGuard Login Link", to: user.email_address
  end
end
