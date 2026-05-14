class Subscription < ApplicationRecord
  belongs_to :user

  enum :status, { active: 0, canceled: 1, past_due: 2 }

  validates :stripe_subscription_id, presence: true, uniqueness: true
  validates :stripe_customer_id, presence: true
  validates :status, presence: true

  scope :active, -> { where(status: :active) }
  scope :canceled, -> { where(status: :canceled) }
  scope :past_due, -> { where(status: :past_due) }

  def self.create_or_update_from_stripe_event(event)
    subscription_data = event.data.object
    customer_id = subscription_data.customer

    stripe_subscription_id = subscription_data.id
    subscription = find_or_initialize_by(stripe_subscription_id:)

    subscription.stripe_customer_id = customer_id
    subscription.status = stripe_status_to_enum(subscription_data.status)
    subscription.current_period_start = Time.at(subscription_data.current_period_start)
    subscription.current_period_end = Time.at(subscription_data.current_period_end)

    if subscription.user_id.nil?
      user = User.find_by(stripe_customer_id: customer_id)
      subscription.user_id = user.id if user
    end

    subscription.save!
    subscription
  end

  def self.create_or_update_from_stripe_subscription(stripe_subscription, user = nil)
    customer_id = stripe_subscription.customer
    stripe_subscription_id = stripe_subscription.id

    subscription = find_or_initialize_by(stripe_subscription_id:)
    subscription.stripe_customer_id = customer_id
    subscription.status = stripe_status_to_enum(stripe_subscription.status)
    subscription.current_period_start = Time.at(stripe_subscription.current_period_start)
    subscription.current_period_end = Time.at(stripe_subscription.current_period_end)

    if subscription.user_id.nil? && user
      subscription.user_id = user.id
    elsif subscription.user_id.nil?
      found_user = User.find_by(stripe_customer_id: customer_id)
      subscription.user_id = found_user.id if found_user
    end

    subscription.save!
    subscription
  end

  def self.stripe_status_to_enum(status)
    case status
    when "active"
      :active
    when "past_due"
      :past_due
    when "canceled"
      :canceled
    else
      :canceled
    end
  end
end
