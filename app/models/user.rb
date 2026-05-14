class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :submissions, dependent: :destroy
  has_many :webhook_endpoints, dependent: :destroy
  has_one :subscription, dependent: :destroy
  has_many :login_tokens, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  validates :email_address,
            presence: true,
            uniqueness: { case_sensitive: false },
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }

  def has_active_subscription?
    subscription&.active?
  end

  # TODO: the uuid/id is used as the public key for user at the moment - change it to something else
end
