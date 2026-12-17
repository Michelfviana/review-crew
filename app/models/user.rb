class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :review_runs, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  MIN_PASSWORD_LENGTH = 8

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  # Applies to sign up and password resets alike; nil means "unchanged".
  validates :password, length: { minimum: MIN_PASSWORD_LENGTH, message: "must be at least %{count} characters" }, allow_nil: true
end
