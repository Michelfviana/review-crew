class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :protect_reset_response, only: %i[ edit update ]
  rescue_from ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound, with: :invalid_reset_link
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: "Try again later." }

  def new
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end

    redirect_to new_session_path, notice: "Password reset instructions sent (if user with that email address exists)."
  end

  def edit
    @token = reset_token(request.query_parameters)
    User.find_by_password_reset_token!(@token)
  end

  def update
    @token = reset_token(request.request_parameters)

    if reset_password
      redirect_to new_session_path, notice: "Password has been reset.", status: :see_other
    else
      flash.now[:alert] = "Enter matching passwords of at least #{User::MIN_PASSWORD_LENGTH} characters."
      render :edit, status: :unprocessable_content
    end
  end

  private
    def reset_token(parameters)
      token = parameters["token"]
      return token if token.is_a?(String) && token.present?

      raise ActiveSupport::MessageVerifier::InvalidSignature
    end

    def reset_password
      User.transaction do
        # Check the token against the locked digest so concurrent resets cannot both use it.
        user = User.lock.find_by_token_for!(:password_reset, @token)
        credentials = ActionController::Parameters.new(request.request_parameters).permit(:password, :password_confirmation)
        next false if credentials[:password].blank? || credentials[:password_confirmation].blank?

        if user.update(credentials) && user.saved_change_to_password_digest?
          user.sessions.destroy_all
          true
        else
          false
        end
      end
    end

    def protect_reset_response
      no_store
      response.set_header("Referrer-Policy", "strict-origin")
    end

    def invalid_reset_link
      redirect_to new_password_path, alert: "Password reset link is invalid or has expired.", status: :see_other
    end
end
