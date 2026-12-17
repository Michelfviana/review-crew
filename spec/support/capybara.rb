require "capybara/rspec"
require "capybara/cuprite"

Capybara.register_driver(:cuprite) do |app|
  Capybara::Cuprite::Driver.new(app, window_size: [ 1280, 900 ], js_errors: true, process_timeout: 30, timeout: 15)
end

RSpec.configure do |config|
  config.before(:each, type: :system) { driven_by :cuprite }
end
