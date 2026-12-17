class ApplicationMailer < ActionMailer::Base
  # Relays usually accept only a verified sender: set MAIL_FROM in production.
  default from: -> { ENV["MAIL_FROM"].presence || "Review Crew <no-reply@#{ENV.fetch("APP_HOST", "localhost")}>" }
  layout "mailer"
end
