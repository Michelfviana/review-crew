module FixtureHelpers
  def diff_fixture(name) = Rails.root.join("spec/fixtures/diffs/#{name}.diff").read
end
RSpec.configure { |config| config.include FixtureHelpers }
