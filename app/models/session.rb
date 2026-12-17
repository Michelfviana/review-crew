class Session < ApplicationRecord
  belongs_to :user

  after_destroy_commit :disconnect_sockets

  private
    def disconnect_sockets
      ActionCable.server.remote_connections.where(current_session: self).disconnect(reconnect: false)
    end
end
