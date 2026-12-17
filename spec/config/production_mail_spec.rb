require "rails_helper"
require "open3"

RSpec.describe "Production mail configuration" do
  it "generates HTTPS reset links for APP_HOST and configures the SMTP relay" do
    settings = {
      "RAILS_ENV" => "production",
      "SECRET_KEY_BASE_DUMMY" => "1",
      "APP_HOST" => "review.example.test",
      "SMTP_ADDRESS" => "smtp.example.test",
      "SMTP_PORT" => "2525",
      "SMTP_USER_NAME" => "mailer",
      "SMTP_PASSWORD" => "test-password",
      "SMTP_AUTHENTICATION" => "login",
      "MAIL_FROM" => "Review Crew <reviews@review.example.test>"
    }
    probe = <<~RUBY
      user = Struct.new(:email_address, :password_reset_token, :password_reset_token_expires_in)
        .new("recipient@example.test", "test-token", 900)
      mail = PasswordsMailer.reset(user)
      puts JSON.generate({
        from: mail[:from].to_s,
        reset_url: mail.text_part.decoded.lines.find { |line| line.start_with?("http") }.strip,
        smtp: ActionMailer::Base.smtp_settings.slice(:address, :port, :user_name, :password, :authentication, :enable_starttls)
      })
    RUBY

    output, errors, status = Open3.capture3(settings, "bin/rails", "runner", probe, chdir: Rails.root)
    expect(status).to be_success, errors
    config = JSON.parse(output.lines.last, symbolize_names: true)
    # Codex re-review: the sender was the from@example.com placeholder, which
    # relays that require a verified sender reject.
    expect(config.fetch(:from)).to eq("Review Crew <reviews@review.example.test>")
    expect(URI.parse(config.fetch(:reset_url))).to have_attributes(scheme: "https", host: "review.example.test")
    expect(config.fetch(:smtp)).to eq(
      address: "smtp.example.test", port: 2525, user_name: "mailer", password: "test-password",
      authentication: "login", enable_starttls: true
    )
  end
end
