# Run with bin/ci: the same steps as .github/workflows/ci.yml.
CI.run do
  step "Setup", "bin/setup --skip-server"
  step "Style: Ruby", "bin/rubocop"
  step "Autoloading", "bin/rails zeitwerk:check"
  step "Security: Gem audit", "bin/bundler-audit"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
  step "Tests: CSS build", "bin/rails tailwindcss:build"
  step "Tests: RSpec", "RAILS_ENV=test bin/rails db:prepare && bundle exec rspec"
end
