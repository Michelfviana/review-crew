FactoryBot.define do
  factory :finding do
    agent_step
    review_run { agent_step.review_run }
    severity { "high" }
    category { "xss" }
    file_path { "app/views/reports/show.html.erb" }
    line { 3 }
    title { "Output marked as HTML-safe" }
    body { "html_safe disables escaping." }
  end
end
