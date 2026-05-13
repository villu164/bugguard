class Submission < ApplicationRecord
  belongs_to :user

  validates :title, presence: true
  validates :description, presence: true
  validates :reporter_email, 
            presence: true, 
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }
  encrypts :reporter_email, deterministic: true, downcase: true
  encrypts :title

  after_create_commit -> { 
    broadcast_prepend_to [user, :submissions], target: "submissions" 
  }
end
