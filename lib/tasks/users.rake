namespace :users do
  set_paid_access = lambda do |args, enabled|
    abort "Provide the account's email address." if args[:email].blank?

    User.transaction do
      user = User.lock.find_by(email_address: args[:email])
      abort "Account not found." unless user

      user.update!(paid_llm_access: enabled)
    end
  end

  desc "Grant paid LLM access to an existing account"
  task :grant_paid, [ :email ] => :environment do |_task, args|
    set_paid_access.call(args, true)
  end

  desc "Revoke paid LLM access from an existing account"
  task :revoke_paid, [ :email ] => :environment do |_task, args|
    set_paid_access.call(args, false)
  end
end
