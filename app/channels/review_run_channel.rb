class ReviewRunChannel < ActionCable::Channel::Base
  extend Turbo::Streams::StreamName
  include Turbo::Streams::StreamName::ClassMethods

  def subscribed
    user = current_session.user
    run = user.review_runs.find_by(id: params[:run_id])
    return reject unless run && verified_stream_name_from_params == "#{user.to_gid_param}:#{run.to_gid_param}"

    # The signed subscription includes the owner. Refresh broadcasts still use
    # the run's stream, which keeps the model's broadcast contract intact.
    stream_from run.to_gid_param
  end
end
