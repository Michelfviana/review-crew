class PaidUsagePolicy
  DEFAULT_ACCOUNT_TOKENS = 400_000
  DEFAULT_GLOBAL_TOKENS = 2_000_000
  # Transaction-scoped PostgreSQL lock shared by all paid submissions.
  ADMISSION_LOCK = 1_290_725_241

  def initialize(user)
    @user = user
  end

  def available_providers
    Llm.available_providers.reject { |provider| paid?(provider) && !@user.paid_llm_access? }
  end

  def save(run)
    return run.save unless paid?(run.llm_provider)

    ReviewRun.transaction do
      ReviewRun.connection_pool.with_connection do |connection|
        connection.execute("SELECT pg_advisory_xact_lock(#{ADMISSION_LOCK})")
      end

      admitted_at = Time.current
      runs_today = daily_runs(admitted_at)

      if !User.lock.find(@user.id).paid_llm_access?
        deny(run, :llm_provider, "requires paid access")
      elsif runs_today.where(user_id: @user.id).sum(:token_budget) + run.token_budget > account_limit
        deny(run, :base, "Your daily paid token limit would be exceeded.")
      elsif runs_today.sum(:token_budget) + run.token_budget > global_limit
        deny(run, :base, "The global daily paid token limit would be exceeded.")
      else
        run.created_at = admitted_at
        run.save
      end
    end
  end

  private
    def deny(run, attribute, message)
      run.errors.add(attribute, message)
      false
    end

    # Count allocations for the UTC admission day, including pending and failed runs.
    def daily_runs(admitted_at)
      day = admitted_at.utc.beginning_of_day
      providers = Llm::PROVIDERS.select { |provider| paid?(provider) }
      ReviewRun.where(llm_provider: providers, created_at: day...day.next_day)
    end

    def paid?(provider)
      provider == "anthropic" || (provider == "ollama" && !local_ollama?)
    end

    def local_ollama?
      url = URI.parse(ENV.fetch("OLLAMA_URL", "http://localhost:11434"))
      return false unless url.is_a?(URI::HTTP)

      %w[localhost 127.0.0.1 ::1].include?(url.hostname&.downcase)
    rescue URI::InvalidURIError
      false
    end

    def account_limit = token_limit("PAID_LLM_DAILY_ACCOUNT_TOKENS", DEFAULT_ACCOUNT_TOKENS)

    def global_limit = token_limit("PAID_LLM_DAILY_GLOBAL_TOKENS", DEFAULT_GLOBAL_TOKENS)

    def token_limit(name, default)
      Integer(ENV.fetch(name, default.to_s), 10, exception: false) || 0
    end
end
