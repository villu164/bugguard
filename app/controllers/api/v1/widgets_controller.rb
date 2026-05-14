class Api::V1::WidgetsController < ApplicationController
  skip_before_action :verify_authenticity_token, only: %i[embed submit]
  allow_unauthenticated_access only: %i[embed submit]
  before_action :set_user_from_key, only: %i[embed submit]
  before_action :check_subscription, only: %i[embed submit]

  def embed
  end

  def submit
    submission = @user.submissions.build(submission_params)

    if submission.save
      render json: { success: true, message: "Vulnerability #{submission.id} reported securely." }
    else
      render json: { success: false, errors: submission.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def preview
    render layout: false
  end

  private

  def set_user_from_key
    @user = User.find_by!(id: params[:key])
  end

  def check_subscription
    unless @user.has_active_subscription?
      return render json: {
        error: "Subscription required",
        message: "This widget requires an active subscription. Please upgrade to continue.",
        checkout_url: "#{root_url}billing/checkout_premium"
      }, status: :forbidden
    end
  end

  def submission_params
    params.expect(submission: %i[title description severity reporter_email])
  end
end
