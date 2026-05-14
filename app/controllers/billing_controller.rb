class BillingController < ApplicationController
  allow_unauthenticated_access

  def checkout_premium
    # GET request - show the form
    return if request.get?

    # POST request - process the checkout
    email = params[:email]
    return render :checkout_premium, status: :unprocessable_entity if email.blank?

    session = Stripe::Checkout::Session.create(
      payment_method_types: ["card"],
      mode: "subscription",
      customer_email: email,
      line_items: [
        {
          price: StripeConfig.price_id,
          quantity: 1
        }
      ],
      success_url: "#{root_url}billing/checkout_success?session_id={CHECKOUT_SESSION_ID}",
      cancel_url: "#{root_url}billing/checkout_premium"
    )

    redirect_to session.url, allow_other_host: true
  rescue Stripe::InvalidRequestError => e
    Rails.logger.error("Stripe checkout error: #{e.message}")
    render :checkout_premium, status: :unprocessable_entity
  end

  def checkout_success
    session_id = params[:session_id]
    return redirect_to root_path if session_id.blank?

    begin
      session = Stripe::Checkout::Session.retrieve(session_id)
      subscription = Stripe::Subscription.retrieve(session.subscription) if session.subscription
    rescue Stripe::InvalidRequestError => e
      Rails.logger.error("Stripe session retrieval error: #{e.message}")
      return redirect_to root_path
    end

    # Check if user already exists
    email = session.customer_email.downcase
    user = User.find_by(email_address: email) || User.find_by(stripe_email: email)

    # Create user if doesn't exist
    unless user
      password = SecureRandom.alphanumeric(16)
      user = User.create!(
        email_address: email,
        stripe_email: email,
        stripe_customer_id: session.customer,
        password:
      )
    end

    # Update Stripe customer ID if not set
    user.update(stripe_customer_id: session.customer) if user.stripe_customer_id.blank?

    # Create or update subscription
    if subscription
      Subscription.find_or_create_by!(stripe_subscription_id: subscription.id) do |sub|
        sub.user = user
        sub.stripe_customer_id = session.customer
        sub.status = Subscription.stripe_status_to_enum(subscription.status)
        sub.current_period_start = Time.at(subscription.current_period_start)
        sub.current_period_end = Time.at(subscription.current_period_end)
      end
    end

    # Generate login token
    login_token = LoginToken.generate_for_user(user)

    # Send login link email
    UserMailer.login_link(user, login_token).deliver_later

    render :checkout_success, locals: { email: }
  end

  def checkout_canceled
  end
end
