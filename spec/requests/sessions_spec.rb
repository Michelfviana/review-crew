require "rails_helper"

RSpec.describe "Sign out", type: :request do
  it "disconnects only the current session's sockets" do
    user = create(:user)
    other_login = user.sessions.create!
    sign_in(user)
    login = user.sessions.where.not(id: other_login.id).sole
    expect(ActionCable.server).to receive(:broadcast).with("action_cable/#{login.to_gid_param}", { type: "disconnect", reconnect: false })
    expect(ActionCable.server).not_to receive(:broadcast).with("action_cable/#{other_login.to_gid_param}", anything)

    delete session_path

    expect(response).to redirect_to(new_session_path)
    expect(user.sessions.reload).to contain_exactly(other_login)
  end
end
