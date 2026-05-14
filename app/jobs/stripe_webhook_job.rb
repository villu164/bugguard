class StripeWebhookJob < ApplicationJob
  queue_as :default
  retry_on StandardError, wait: :exponentially_longer, attempts: 5

  def perform(event_type, event_data)
    case event_type
    when "checkout.session.completed"
      handle_checkout_completed(event_data)
    when "customer.subscription.updated"
      handle_subscription_updated(event_data)
    when "customer.subscription.deleted"
      handle_subscription_deleted(event_data)
    else
      Rails.logger.info("Unhandled Stripe event: #{event_type}")
    end
  end

  private

  def handle_checkout_completed(event_data)
    customer_id = event_data["customer"]
    email = event_data["customer_email"]
    subscription_id = event_data["subscription"]

    return unless customer_id && email && subscription_id

    begin
      # Find or create user
      user = User.find_by(stripe_customer_id: customer_id)
      user_is_new = user.nil?

      unless user
        user = User.create!(
          email_address: email,
          password: SecureRandom.hex(16),
          stripe_customer_id: customer_id,
          stripe_email: email
        )
      end

      # Create or update subscription
      Subscription.find_or_create_by!(stripe_subscription_id: subscription_id) do |subscription|
        subscription.user = user
        subscription.stripe_customer_id = customer_id
        subscription.status = :active
        subscription.current_period_start = Time.current
        subscription.current_period_end = 1.month.from_now
      end

      # Generate login token and send email (only for new users)
      if user_is_new
        token = LoginToken.generate_for_user(user)
        UserMailer.login_link(user, token).deliver_now
      end
    rescue => e
      Rails.logger.error("Failed to handle checkout completion: #{e.message}")
      raise
    end
  end

  def handle_subscription_updated(event_data)
    subscription_id = event_data["id"]
    customer_id = event_data["customer"]
    status = event_data["status"]

    return unless subscription_id && customer_id && status

    begin
      user = User.find_by(stripe_customer_id: customer_id)
      return unless user

      subscription = user.subscription
      return unless subscription

      subscription.update!(
        status: Subscription.stripe_status_to_enum(status),
        current_period_start: event_data["current_period_start"]&.then { |t| Time.zone.at(t) },
        current_period_end: event_data["current_period_end"]&.then { |t| Time.zone.at(t) }
      )
    rescue => e
      Rails.logger.error("Failed to handle subscription update: #{e.message}")
      raise
    end
  end

  def handle_subscription_deleted(event_data)
    subscription_id = event_data["id"]
    return unless subscription_id

    begin
      subscription = Subscription.find_by(stripe_subscription_id: subscription_id)
      subscription&.update(status: :canceled)
    rescue => e
      Rails.logger.error("Failed to handle subscription deletion: #{e.message}")
      raise
    end
  end
end
