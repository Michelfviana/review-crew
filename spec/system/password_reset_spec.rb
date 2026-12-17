require "rails_helper"

RSpec.describe "Password reset in the browser", type: :system do
  around do |example|
    previous = PasswordsController.allow_forgery_protection
    PasswordsController.allow_forgery_protection = true
    example.run
  ensure
    PasswordsController.allow_forgery_protection = previous
  end

  it "submits the reset form with CSRF protection and signs in with the new password" do
    user = create(:user)
    new_password = "another-long-password"
    visit edit_password_path(token: user.password_reset_token)
    fill_in "New password", with: new_password
    fill_in "Confirm password", with: new_password
    click_button "Save"

    expect(page).to have_current_path(new_session_path)
    expect(page).to have_text("Password has been reset.")
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: new_password
    click_button "Sign in"

    expect(page).to have_text("Your reviews")
  end
end
