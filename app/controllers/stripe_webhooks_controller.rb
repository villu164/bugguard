class StripeWebhooksController < ApplicationController
  skip_before_action :verify_authenticity_token
  allow_unauthenticated_access

  def create
    payload = request.body.read
    sig_header = request.headers["Stripe-Signature"]

    begin
      config = StripeConfig.instance
      event = Stripe::Webhook.construct_event(
        payload,
        sig_header,
        config.webhook_secret
      )
    rescue JSON::ParserError => e
      Rails.logger.error("Invalid JSON: #{e.message}")
      return render json: { error: "Invalid payload" }, status: :bad_request
    rescue Stripe::SignatureVerificationError => e
      Rails.logger.error("Invalid signature: #{e.message}")
      return render json: { error: "Invalid signature" }, status: :bad_request
    end

    handle_event(event)
    render json: { success: true }, status: :ok
  end

  private

  def handle_event(event)
    case event.type
    when "checkout.session.completed"
      handle_checkout_session_completed(event)
    when "customer.subscription.updated"
      handle_subscription_updated(event)
    when "customer.subscription.deleted"
      handle_subscription_deleted(event)
    else
      Rails.logger.info("Unhandled event type: #{event.type}")
    end
  end

  def handle_checkout_session_completed(event)
    session = event.data.object
    subscription_id = session.subscription
    return unless subscription_id

    begin
      subscription = Stripe::Subscription.retrieve(subscription_id)
      Subscription.create_or_update_from_stripe_event(event)
    rescue Stripe::InvalidRequestError => e
      Rails.logger.error("Error retrieving subscription: #{e.message}")
    end
  end

  def handle_subscription_updated(event)
    Subscription.create_or_update_from_stripe_event(event)
  end

  def handle_subscription_deleted(event)
    subscription_data = event.data.object
    subscription = Subscription.find_by(stripe_subscription_id: subscription_data.id)
    subscription&.update(status: :canceled)
  end
end
