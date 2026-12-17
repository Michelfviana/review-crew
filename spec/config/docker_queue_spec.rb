require "rails_helper"

RSpec.describe "Docker job processing" do
  it "enables the Puma Solid Queue supervisor in the final image" do
    runtime = Rails.root.join("Dockerfile").read.split(/^FROM /).last

    expect(runtime).to match(/^ENV SOLID_QUEUE_IN_PUMA=1$/)
    expect(runtime).to include('CMD ["./bin/thrust", "./bin/rails", "server"]')
    expect(Rails.root.join("config/puma.rb").read).to include('plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]')
  end
end
