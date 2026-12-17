class RegistrationsController < ApplicationController
  MIN_PASSWORD_LENGTH = 8

  allow_unauthenticated_access
  before_action :redirect_signed_in_user
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { render_throttled }

  def new
    @user = User.new
  end

  def create
    @user = User.new(registration_params)

    if long_enough_password? && @user.save
      start_new_session_for @user
      redirect_to root_url, notice: "Welcome to Review Crew."
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def registration_params
      params.expect(user: [ :email_address, :password, :password_confirmation ])
    end

    def redirect_signed_in_user
      redirect_to root_path if authenticated?
    end

    def long_enough_password?
      return true if @user.password.to_s.length >= MIN_PASSWORD_LENGTH

      @user.validate
      @user.errors.add(:password, "must be at least #{MIN_PASSWORD_LENGTH} characters")
      false
    end

    def render_throttled
      @user = User.new
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      render :new, status: :too_many_requests
    end
end
