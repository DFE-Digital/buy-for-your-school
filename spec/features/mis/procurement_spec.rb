require "rails_helper"

describe "MIS framework procurement" do
  let(:user) { create(:user, :one_supported_school) }

  before do
    Flipper.enable(:mis_c1_procurement)
    Flipper.enable(:mis_c2_award)
    Current.user = user
    user_is_signed_in(user:)
    create(:support_organisation, urn: "100253", name: "Specialist School for Testing")
  end

  it "collects requirements, stores prototype quotes and completes a direct award" do
    visit mis_start_path
    click_button "Start your procurement"
    click_button "I am ready to start"

    expect(page).to have_current_path(/mis\/requirements/)
    choose "Specialist School for Testing"
    fill_in "Number of pupils", with: "300"
    choose "Example current supplier A"
    choose "2 years"
    choose "Yes"
    fill_in "First extension length in years (if applicable)", with: "1"
    check "Finance"
    check "Training"
    click_button "Continue"

    expect(page).to have_current_path(/mis\/review/)

    click_button "Calculate prototype quotes"
    expect(page).to have_content("These are synthetic prototype prices")
    expect(page).to have_content("Prototype MIS supplier A")

    click_link "Choose a buying route"
    choose "Direct award"
    click_button "Continue"
    choose "Prototype MIS supplier B"
    fill_in "Day", with: "1"
    fill_in "Month", with: "9"
    fill_in "Year", with: "2027"
    choose "Yes"
    fill_in "Implementation contact name", with: "Alex Example"
    fill_in "Implementation contact email", with: "alex@example.test"
    click_button "Continue"

    expect(page).to have_content("Call-off preview")
    expect(page).to have_content("not an approved call-off")
    expect(page).to have_content("How to sign your contract")
  end

  it "shows a prototype tender-pack summary for a buyer-run further competition" do
    procurement = create(:mis_procurement, user:, quoted_at: Time.current)
    procurement.quotes.create!(supplier: "Prototype MIS supplier A", total: 1_000, breakdown: { prototype_only: true })
    procurement.create_award!(route: :further_competition)

    visit mis_further_competition_path(procurement)
    choose "I will run it"
    click_button "Continue"

    expect(page).to have_content("Tender pack preview")
    expect(page).to have_content("not an approved tender pack")
    expect(page).to have_content("No tender-pack download is available")
  end

  it "explains why the DfE-run competition branch cannot be completed yet" do
    procurement = create(:mis_procurement, user:, quoted_at: Time.current)
    procurement.quotes.create!(supplier: "Prototype MIS supplier A", total: 1_000, breakdown: { prototype_only: true })
    procurement.create_award!(route: :further_competition)

    expect {
      visit mis_further_competition_path(procurement)
      choose "I want DfE to run it"
      click_button "Continue"
    }.not_to change(Support::Case, :count)

    expect(page).to have_content("DfE support is not available in this prototype")
    expect(page).to have_content("category and service level have not been agreed")
  end
end
