# Run using bin/ci

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"

  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
  step "Security: Gem audit", "bin/bundler-audit check --update"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"

  step "Prepare test database", "env RAILS_ENV=test bin/rails db:prepare"
  step "Build Tailwind CSS", "env RAILS_ENV=test bin/rails tailwindcss:build"
  step "Tests: RSpec", "env RAILS_ENV=test bundle exec rspec"
end
