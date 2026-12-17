require "rails_helper"

RSpec.describe "Colour theme", type: :system do
  def theme = page.evaluate_script("document.documentElement.dataset.theme")

  def dark? = page.evaluate_script("document.documentElement.classList.contains('dark')")

  it "cycles system → light → dark and keeps the choice across pages" do
    visit new_session_path
    expect(theme).to eq("system")

    click_button "Change colour theme"
    expect(theme).to eq("light")
    expect(dark?).to be(false)

    click_button "Change colour theme"
    expect(theme).to eq("dark")
    expect(dark?).to be(true)

    visit new_registration_path
    expect(theme).to eq("dark")
    expect(dark?).to be(true)

    click_button "Change colour theme"
    expect(theme).to eq("system")
  end
end
