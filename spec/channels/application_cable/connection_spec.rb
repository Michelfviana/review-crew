require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "identifies the socket by the signed login session" do
    login = create(:user).sessions.create!
    cookies.signed[:session_id] = login.id

    connect

    expect(connection.current_session).to eq(login)
    expect(connection.connection_identifier).to eq(login.to_gid_param)
  end

  it "rejects a cookie for a revoked login session" do
    login = create(:user).sessions.create!
    cookies.signed[:session_id] = login.id
    login.destroy!

    expect { connect }.to have_rejected_connection
  end
end
