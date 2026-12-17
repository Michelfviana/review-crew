module RequestHelpers
  def sign_in(user)
    post session_path, params: { email_address: user.email_address, password: user.password }
  end

  # The test environment uses a null cache store, which never counts.
  def stub_rate_limit_store(controller)
    memory = ActiveSupport::Cache::MemoryStore.new
    allow(controller.cache_store).to receive(:increment) { |*args, **options| memory.increment(*args, **options) }
  end
end
RSpec.configure { |config| config.include RequestHelpers, type: :request }
