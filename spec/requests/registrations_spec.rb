require "rails_helper"

RSpec.describe "Registrations", type: :request do
  let(:valid) { { email_address: "new@example.com", password: "correct-horse", password_confirmation: "correct-horse" } }

  it "renders the sign up form" do
    get new_registration_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Create your account")
  end

  it "creates the user and signs them in" do
    expect { post registration_path, params: { user: valid } }.to change(User, :count).by(1)

    expect(response).to redirect_to(root_url)
    follow_redirect!
    expect(response).to have_http_status(:ok)
  end

  it "rejects a password shorter than 8 characters" do
    post registration_path, params: { user: valid.merge(password: "short", password_confirmation: "short") }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("at least 8 characters")
    expect(User.count).to eq(0)
  end

  it "rejects a mismatched confirmation" do
    post registration_path, params: { user: valid.merge(password_confirmation: "something-else") }

    expect(response).to have_http_status(:unprocessable_content)
    expect(User.count).to eq(0)
  end

  it "ignores attributes outside the permitted list" do
    post registration_path, params: { user: valid.merge(id: 4242) }

    expect(User.last.id).not_to eq(4242)
  end

  it "rate limits repeated attempts" do
    stub_rate_limit_store(RegistrationsController)

    11.times { post registration_path, params: { user: valid.merge(password: "short") } }

    expect(response).to have_http_status(:too_many_requests)
  end
end
