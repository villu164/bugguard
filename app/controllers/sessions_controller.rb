class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create login_with_token ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Try another email address or password."
    end
  end

  def login_with_token
    login_token = LoginToken.find_by(token: params[:token])

    if login_token&.token_valid?
      start_new_session_for(login_token.user)
      login_token.consume!
      redirect_to dashboards_show_path
    else
      redirect_to new_session_path, alert: "This login link is invalid or has expired. Please try again."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
