class StripeWebhooksController < ApplicationController
  skip_before_action :verify_authenticity_token
  allow_unauthenticated_access

  def create
    payload = request.body.read
    sig_header = request.headers["Stripe-Signature"]

    # Get webhook secret from ENV, DB, or credentials (priority order)
    webhook_secret = ENV['STRIPE_WEBHOOK_SECRET'].presence ||
                     (StripeConfig.first&.webhook_secret rescue nil) ||
                     Rails.application.credentials.dig(:stripe, :webhook_secret)

    if webhook_secret.blank?
      Rails.logger.error("Stripe webhook secret not configured")
      return render json: { error: "Webhook not configured" }, status: :bad_request
    end

    begin
      event = Stripe::Webhook.construct_event(
        payload,
        sig_header,
        webhook_secret
      )
    rescue JSON::ParserError => e
      Rails.logger.error("Invalid JSON: #{e.message}")
      WebhookLog.create!(
        event_type: "unknown",
        stripe_event_id: "unknown",
        status: :failed,
        payload: payload,
        error_message: "Invalid payload: #{e.message}"
      )
      return render json: { error: "Invalid payload" }, status: :bad_request
    rescue Stripe::SignatureVerificationError => e
      Rails.logger.error("Invalid signature: #{e.message}")
      parsed_event_type = extract_event_type_from_payload(payload)
      WebhookLog.create!(
        event_type: parsed_event_type,
        stripe_event_id: "unknown",
        status: :failed,
        payload: payload,
        error_message: "Invalid signature: #{e.message}"
      )
      return render json: { error: "Invalid signature" }, status: :bad_request
    end

    # Log successful webhook receipt
    WebhookLog.create!(
      event_type: event.type,
      stripe_event_id: event.id,
      status: :success,
      payload: JSON.parse(payload)
    )

    # Enqueue background job for webhook processing (survive all errors)
    # Convert Stripe objects to plain JSON-serializable hashes
    event_data = JSON.parse(JSON.generate(event.data.object.to_h))
    StripeWebhookJob.perform_later(event.type, event_data)

    # Always respond 200 to Stripe to prevent retries (job handles failures)
    render json: { success: true }, status: :ok
  rescue => e
    Rails.logger.error("Unexpected webhook error: #{e.message}\n#{e.backtrace.join("\n")}")
    WebhookLog.create!(
      event_type: "unknown",
      stripe_event_id: "unknown",
      status: :error,
      payload: payload,
      error_message: "Unexpected error: #{e.message}"
    )
    # Still return 200 to prevent Stripe retries - issue logged for manual intervention
    render json: { success: true }, status: :ok
  end

  private

  def extract_event_type_from_payload(payload)
    JSON.parse(payload)["type"]
  rescue
    "unknown"
  end
end
