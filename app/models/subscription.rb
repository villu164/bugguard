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

  private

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
