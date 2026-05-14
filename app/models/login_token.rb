class LoginToken < ApplicationRecord
  belongs_to :user

  validates :token, presence: true, uniqueness: true
  validates :expires_at, presence: true

  scope :active, -> { where("expires_at > ? AND used_at IS NULL", Time.current) }

  def self.generate_for_user(user)
    token = SecureRandom.hex(32)
    create!(
      user:,
      token:,
      expires_at: 24.hours.from_now
    )
  end

  def token_valid?
    !used? && !expired?
  end

  def used?
    used_at.present?
  end

  def expired?
    expires_at < Time.current
  end

  def consume!
    update!(used_at: Time.current)
  end
end
