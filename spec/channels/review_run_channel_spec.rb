require "rails_helper"

RSpec.describe "Review run subscriptions", type: :request do
  it "signs an owner-scoped subscription without exposing a signature for the broadcast stream" do
    owner = create(:user)
    run = create(:review_run, user: owner)
    sign_in(owner)

    get review_run_path(run)

    source = Nokogiri::HTML5(response.body).at_css("turbo-cable-stream-source")
    expect(source["channel"]).to eq("ReviewRunChannel")
    expect(source["data-run-id"]).to eq(run.id.to_s)
    stream_name = Turbo::StreamsChannel.verified_stream_name(source["signed-stream-name"])
    expect(stream_name).to eq([ owner.to_gid_param, run.to_gid_param ].join(":"))
  end
end

RSpec.describe ReviewRunChannel, type: :channel do
  let(:run) { create(:review_run) }
  let(:signature) { Turbo::StreamsChannel.signed_stream_name([ run.user, run ]) }

  # Codex re-review: run-only signatures issued before the owner check still
  # verify on the stock Turbo channel, so broadcasts must not go to that name.
  it "streams the run's broadcasts from an internal name that is never signed" do
    stub_connection(current_session: run.user.sessions.create!)

    subscribe(run_id: run.id, signed_stream_name: signature)

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(run.broadcast_stream)
    expect(run.broadcast_stream).not_to eq(run.to_gid_param)
    expect(run.broadcast_stream).not_to eq(Turbo::StreamsChannel.verified_stream_name(signature))
  end

  it "rejects another account that presents the owner's valid signature" do
    stub_connection(current_session: create(:user).sessions.create!)

    subscribe(run_id: run.id, signed_stream_name: signature)

    expect(subscription).to be_rejected
  end

  it "rejects a signature for a different run owned by the same account" do
    stub_connection(current_session: run.user.sessions.create!)
    other_run = create(:review_run, user: run.user)

    subscribe(run_id: other_run.id, signed_stream_name: signature)

    expect(subscription).to be_rejected
  end
end
