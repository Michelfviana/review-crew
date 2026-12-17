require "rails_helper"

RSpec.describe PasswordsMailer, type: :mailer do
  let(:user) { create(:user) }

  it "uses an edit URL with the token in the query in both email formats" do
    mail = described_class.reset(user)
    html = Nokogiri::HTML5(mail.html_part.decoded)
    text_link = mail.text_part.decoded.lines.find { |line| line.start_with?("http") }.strip

    [ html.at_css("a")["href"], text_link ].each do |link|
      uri = URI.parse(link)
      expect(uri.path).to eq("/passwords/edit")
      token = URI.decode_www_form(uri.query).to_h.fetch("token")
      expect(User.find_by_password_reset_token(token)).to eq(user)
    end
  end

  it "keeps the email body out of Action Mailer's delivery log payload" do
    payloads = []
    listener = ->(event) { payloads << event.payload }
    ActiveSupport::Notifications.subscribed(listener, "deliver.action_mailer") do
      described_class.reset(user).deliver_now
    end

    expect(payloads.sole[:mail]).to be_nil
  end
end
