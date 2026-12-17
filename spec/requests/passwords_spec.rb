require "rails_helper"

RSpec.describe "Password resets", type: :request do
  let(:user) { create(:user) }
  let(:token) { user.password_reset_token }
  let(:new_password) { "another-long-password" }

  it "filters the query token and renders a form that posts it in the body" do
    get "/passwords/edit", params: { token: }

    expect(response).to have_http_status(:ok)
    expect(request.filtered_path).to eq("/passwords/edit?token=[FILTERED]")
    expect(response.headers["Referrer-Policy"]).to eq("strict-origin")
    expect(response.headers["Cache-Control"]).to eq("no-store")
    page = Nokogiri::HTML5(response.body)
    form = page.at_css('form[action="/passwords/reset"][method="post"]')
    expect(form.at_css('input[type="hidden"][name="token"]')["value"]).to eq(token)
  end

  it "filters a reset token when its query key is percent-encoded" do
    get "/passwords/edit?%74oken=#{URI.encode_www_form_component(token)}"

    expect(response).to have_http_status(:ok)
    expect(request.filtered_path).to eq("/passwords/edit?%74oken=[FILTERED]")
  end

  it "rejects an update token supplied only in the query string" do
    post reset_password_path(token:), params: { password: new_password, password_confirmation: new_password }

    expect(response).to redirect_to(new_password_path)
    expect(user.reload.authenticate(new_password)).to be(false)
  end

  {
    "omitted passwords" => {},
    "empty passwords" => { password: "", password_confirmation: "" },
    "whitespace passwords" => { password: "        ", password_confirmation: "        " },
    "omitted confirmation" => { password: "another-long-password" }
  }.each do |case_name, credentials|
    it "rejects #{case_name} without changing the digest or revoking sessions" do
      login = user.sessions.create!
      original_digest = user.password_digest

      post "/passwords/reset", params: { token: }.merge(credentials)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.location).to be_nil
      expect(user.reload.password_digest).to eq(original_digest)
      expect(user.sessions).to include(login)
      expect(User.find_by_password_reset_token(token)).to eq(user)
    end
  end

  it "revokes and disconnects the user's sessions after changing the digest and invalidates the reset token" do
    logins = Array.new(2) { user.sessions.create! }
    other_login = create(:user).sessions.create!
    expect(ActionCable.server).to receive(:broadcast).with("action_cable/#{logins.first.to_gid_param}", { type: "disconnect", reconnect: false })
    expect(ActionCable.server).to receive(:broadcast).with("action_cable/#{logins.last.to_gid_param}", { type: "disconnect", reconnect: false })
    expect(ActionCable.server).not_to receive(:broadcast).with("action_cable/#{other_login.to_gid_param}", anything)

    post "/passwords/reset", params: { token:, password: new_password, password_confirmation: new_password }

    expect(response).to redirect_to(new_session_path)
    expect(response).to have_http_status(:see_other)
    expect(user.reload.authenticate(new_password)).to eq(user)
    expect(user.sessions).to be_empty
    expect(Session.exists?(other_login.id)).to be(true)
    expect(User.find_by_password_reset_token(token)).to be_nil
  end
end
