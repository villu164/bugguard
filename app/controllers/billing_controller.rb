class BillingController < ApplicationController
  allow_unauthenticated_access

  def checkout_premium
    # GET/HEAD request - show the form
    return if request.get? || request.head?

    # POST request - process the checkout
    email = params[:email]
    return render :checkout_premium, status: :unprocessable_entity if email.blank?

    session = Stripe::Checkout::Session.create(
      payment_method_types: [ "card" ],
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
    rescue Stripe::InvalidRequestError => e
      Rails.logger.error("Stripe session retrieval error: #{e.message}")
      return redirect_to root_path
    end

    email = session.customer_email.downcase
    render :checkout_success, locals: { email: }
  end

  def checkout_canceled
  end
end
