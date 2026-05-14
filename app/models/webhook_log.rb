class WebhookLog < ApplicationRecord
  enum :status, { success: 0, failed: 1, error: 2 }

  validates :event_type, :stripe_event_id, :status, presence: true
end
