class ReviewRunChannel < ActionCable::Channel::Base
  extend Turbo::Streams::StreamName
  include Turbo::Streams::StreamName::ClassMethods

  def subscribed
    user = current_session.user
    run = user.review_runs.find_by(id: params[:run_id])
    return reject unless run && verified_stream_name_from_params == "#{user.to_gid_param}:#{run.to_gid_param}"

    # The signed name only identifies the request; broadcasts use an internal
    # name that no signature covers (see ReviewRun#broadcast_stream).
    stream_from run.broadcast_stream
  end
end
