class StripeConfig < ApplicationRecord
  encrypts :public_key
  encrypts :secret_key
  encrypts :webhook_secret

  validates :public_key, :secret_key, :price_id, :webhook_secret, presence: true

  def self.instance
    first || create!
  end
end
