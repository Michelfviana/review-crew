require "rails_helper"

RSpec.describe "Review runs", type: :request do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:valid) { { title: "Risky change", diff: diff_fixture("risky_controller"), llm_provider: "fake" } }

  describe "authentication" do
    it "redirects every action to sign in" do
      run = create(:review_run)

      [ -> { get root_path }, -> { get new_review_run_path }, -> { get review_run_path(run) },
        -> { post review_runs_path, params: { review_run: valid } } ].each do |request|
        request.call
        expect(response).to redirect_to(new_session_path)
      end
      expect(ReviewRun.count).to eq(1)
    end
  end

  context "when signed in" do
    before { sign_in(user) }

    it "lists only the current user's runs, newest first" do
      create(:review_run, user:, title: "Older run", created_at: 2.days.ago)
      create(:review_run, user:, title: "Newer run")
      create(:review_run, title: "Someone else's run")

      get root_path

      expect(response.body).to include("Older run", "Newer run")
      expect(response.body).not_to include("Someone else")
      expect(response.body.index("Newer run")).to be < response.body.index("Older run")
    end

    it "shows an empty state" do
      get root_path

      expect(response.body).to include("No reviews yet")
    end

    it "returns 404 for another user's run" do
      get review_run_path(create(:review_run))

      expect(response).to have_http_status(:not_found)
    end

    it "prefills the sample diff on request" do
      get new_review_run_path(sample: 1)

      expect(response.body).to include("eval(params[:formula])")
    end

    it "creates a run for the current user, enqueues the job and redirects" do
      expect { post review_runs_path, params: { review_run: valid } }
        .to change(user.review_runs, :count).by(1)
        .and have_enqueued_job(ReviewRunJob)

      expect(response).to redirect_to(review_run_path(user.review_runs.last))
    end

    it "redacts the submitted diff from request parameters" do
      post review_runs_path, params: { review_run: valid }

      expect(request.filtered_parameters.dig("review_run", "diff")).to eq("[FILTERED]")
    end

    context "with configured paid providers" do
      around do |example|
        previous = ENV.to_h.slice("ANTHROPIC_API_KEY", "OLLAMA_URL", "PAID_LLM_DAILY_ACCOUNT_TOKENS", "PAID_LLM_DAILY_GLOBAL_TOKENS")
        ENV.update("ANTHROPIC_API_KEY" => "spec-key", "OLLAMA_URL" => "https://models.example.com",
                   "PAID_LLM_DAILY_ACCOUNT_TOKENS" => "400000", "PAID_LLM_DAILY_GLOBAL_TOKENS" => "600000")
        example.run
      ensure
        ENV.delete("ANTHROPIC_API_KEY")
        ENV.delete("OLLAMA_URL")
        ENV.delete("PAID_LLM_DAILY_ACCOUNT_TOKENS")
        ENV.delete("PAID_LLM_DAILY_GLOBAL_TOKENS")
        ENV.update(previous)
      end

      it "hides paid options for an ordinary account" do
        get new_review_run_path

        providers = Nokogiri::HTML5(response.body).css("#review_run_llm_provider option").map { |option| option["value"] }
        expect(providers).to eq([ "fake" ])
      end

      it "rejects direct paid submissions for an ordinary account" do
        %w[anthropic ollama].each do |provider|
          expect { post review_runs_path, params: { review_run: valid.merge(llm_provider: provider) } }.not_to have_enqueued_job
          expect(response).to have_http_status(:unprocessable_content)
        end
        expect(user.review_runs).to be_empty
      end

      it "allows loopback Ollama for an ordinary account" do
        ENV["OLLAMA_URL"] = "http://[::1]:11434"

        post review_runs_path, params: { review_run: valid.merge(llm_provider: "ollama") }

        expect(response).to redirect_to(review_run_path(user.review_runs.sole))
      end

      it "offers paid choices for an entitled account and reserves pending run budgets against both limits" do
        user.update!(paid_llm_access: true)
        get new_review_run_path

        providers = Nokogiri::HTML5(response.body).css("#review_run_llm_provider option").map { |option| option["value"] }
        expect(providers).to contain_exactly("fake", "anthropic", "ollama")
        paid = { review_run: valid.merge(llm_provider: "anthropic") }
        create(:review_run, user:, llm_provider: "anthropic", created_at: 1.day.ago)

        2.times { expect { post review_runs_path, params: paid }.to have_enqueued_job(ReviewRunJob) }
        expect { post review_runs_path, params: paid }.not_to have_enqueued_job
        expect(response.body).to include("Your daily paid token limit")

        other_user = create(:user, paid_llm_access: true)
        sign_in(other_user)
        expect { post review_runs_path, params: paid }.to have_enqueued_job(ReviewRunJob)
        expect { post review_runs_path, params: paid }.not_to have_enqueued_job
        expect(response.body).to include("global daily paid token limit")
        expect { post review_runs_path, params: { review_run: valid } }.to have_enqueued_job(ReviewRunJob)
      end
    end

    it "ignores attributes outside the permitted list" do
      other = create(:user)
      post review_runs_path, params: { review_run: valid.merge(user_id: other.id, status: "completed", token_budget: 999_999) }

      run = ReviewRun.last
      expect(run).to have_attributes(user_id: user.id, status: "pending", token_budget: 200_000)
    end

    it "re-renders the form on invalid input" do
      expect { post review_runs_path, params: { review_run: valid.merge(diff: "") } }.not_to have_enqueued_job

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Diff can&#39;t be blank")
    end

    it "rejects a request without the review_run key" do
      post review_runs_path, params: {}

      expect(response).to have_http_status(:bad_request)
    end

    it "rate limits submissions to 10 per minute" do
      stub_rate_limit_store(ReviewRunsController)

      11.times { post review_runs_path, params: { review_run: valid } }

      expect(response).to have_http_status(:too_many_requests)
      expect(ReviewRun.count).to eq(10)
    end

    it "shows a pending run" do
      run = create(:review_run, user:)

      get review_run_path(run)

      expect(response.body).to include("Pending", "Waiting for the first agent")
      expect(response.body).to include("turbo-cable-stream-source", 'content="morph"')
    end

    it "shows the report with ranked kept findings and discarded ones apart" do
      run = create(:review_run, user:, status: "completed", started_at: 12.seconds.ago, finished_at: Time.current)
      reviewer = create(:agent_step, review_run: run, role: "reviewer", status: "succeeded",
                                     output: { "summary" => "Two issues worth fixing." }, input_tokens: 900, output_tokens: 100)
      step = create(:agent_step, review_run: run, role: "security", status: "failed", error_message: "model timed out")
      create(:finding, agent_step: step, severity: "medium", title: "Medium problem", kept: true)
      create(:finding, agent_step: step, severity: "critical", title: "Critical problem", kept: true)
      create(:finding, agent_step: reviewer, severity: "info", title: "Noise finding", kept: false)

      get review_run_path(run)
      page = Nokogiri::HTML5(response.body)

      expect(page.css("#report").text).to include("Two issues worth fixing.")
      expect(page.css("#report").text.index("Critical problem")).to be < page.css("#report").text.index("Medium problem")
      expect(page.css("#report").text).not_to include("Noise finding")
      expect(page.css("#discarded").text).to include("Noise finding")
      expect(page.css("#pipeline").text).to include("model timed out", "1,000")
    end

    it "labels findings as preliminary while the run is unfinished" do
      run = create(:review_run, user:, status: "reviewing")
      step = create(:agent_step, review_run: run, status: "running")
      create(:finding, agent_step: step, title: "Early finding")

      get review_run_path(run)

      expect(response.body).to include("Preliminary findings", "Early finding")
      expect(response.body).not_to include('id="discarded"')
    end

    it "escapes diff and finding content" do
      run = create(:review_run, user:, title: "<script>alert(1)</script>", diff: "diff --git a/x b/x\n@@ -0,0 +1 @@\n+<img src=x onerror=alert(2)>")
      step = create(:agent_step, review_run: run)
      create(:finding, agent_step: step, body: "<iframe></iframe>")

      get review_run_path(run)

      expect(response.body).not_to include("<script>alert(1)", "<img src=x", "<iframe>")
    end
  end
end
