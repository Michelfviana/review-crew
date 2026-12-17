FactoryBot.define do
  factory :review_run do
    user
    title { "Refactor reports" }
    diff { Rails.root.join("spec/fixtures/diffs/risky_controller.diff").read }
    llm_provider { "fake" }
  end
end
