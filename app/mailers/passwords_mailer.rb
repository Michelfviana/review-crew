class PasswordsMailer < ApplicationMailer
  # Action Mailer includes the complete message in delivery events at debug level.
  def self.set_payload_for_mail(payload, mail)
    super
    payload.delete(:mail)
  end
  private_class_method :set_payload_for_mail

  def reset(user)
    @user = user
    mail subject: "Reset your password", to: user.email_address
  end
end
