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
    click_button "Start procurement"
    click_button "I'm ready to start my procurement"

    expect(page).to have_current_path(/mis\/requirements\/.+\/which-school/)
    choose "Specialist School for Testing"
    click_button "Continue"

    fill_in "Number of pupils", with: "300"
    click_button "Continue"

    expect(page).to have_css("table.govuk-table", text: "Specialist School for Testing")
    expect(page).to have_text("300 pupils")
    click_button "Continue"

    fill_in "Search for your current MIS supplier", with: "York MIS"
    click_button "Continue"

    choose "2 years"
    click_button "Continue"

    choose "Yes"
    click_button "Continue"

    choose "1 year", match: :first
    choose "I do not need a second extension"
    click_button "Continue"

    expect(page).to have_content("Standard features")
    click_button "Continue"

    check "Finance"
    click_button "Continue"

    check "Helpline"
    click_button "Continue"

    expect(page).to have_current_path(/mis\/review/)
    expect(page).to have_content("Review your requirements")
    expect(page).to have_css(".govuk-summary-list__value ul.govuk-list.govuk-list--bullet li", text: "Finance", exact_text: true)
    expect(page).to have_css("h2.govuk-heading-m", text: "Optional services")
    expect(page).to have_link("Change optional services", count: 1)
    expect(page).not_to have_css(".govuk-summary-card")

    click_button "Get quotes"
    expect(page).not_to have_css(".govuk-warning-text")
    expect(page).to have_table("Your results")
    expect(page).to have_content("Prototype MIS supplier A")

    click_link "Prototype MIS supplier A"
    expect(page).to have_css("h1", text: "Prototype MIS supplier A", exact_text: true)
    expect(page).to have_content("Implementation fees")
    expect(page).to have_content("Finance")
    click_link "Back"
    click_link "Review or change your requirements"
    expect(page).to have_css("h1", text: "Review your requirements", exact_text: true)
    click_button "Get quotes"
    click_link "Continue to download all quotes"
    expect(page).to have_css("h1", text: "Get ready to assess supplier quotes", exact_text: true)
    expect(page).to have_link("Download supplier quotes (PDF)")
    expect(page).to have_link("Download supplier comparison data (spreadsheet)")
    expect(page).to have_css("ul.govuk-list--bullet li a", text: "Download supplier quotes (PDF)", exact_text: true)
    expect(page).to have_css("ul.govuk-list--bullet li a", text: "Download supplier comparison data (spreadsheet)", exact_text: true)
    expect(page).to have_link("Read guidance on assessing supplier quotes", href: "#")
    expect(page).to have_css("li strong", text: "have identified the supplier that offers the best value for money.", exact_text: true)
    expect(page).to have_css("li strong", text: "know that you need more information before choosing a supplier.", exact_text: true)
    expect(page).to have_link("Return to my procurements", href: "#")

    visit mis_buying_route_path(user.mis_procurements.sole)
    choose "Direct award"
    click_button "Select this offer"
    choose "Prototype MIS supplier B"
    click_button "Continue"
    fill_in "Day", with: "1"
    fill_in "Month", with: "9"
    fill_in "Year", with: "2027"
    choose "Yes, they can meet these dates"
    click_button "Continue"
    fill_in "Contact name", with: "Alex Example"
    fill_in "Email address", with: "alex@example.test"
    click_button "Continue"
    expect(page).to have_content("What is your current MIS contract value?")
    click_button "Continue"

    expect(page).to have_content("Review your contract documents")
    expect(page).to have_content("not an approved call-off")
    expect(page).to have_link("Download contract documents")
    click_link "Continue"
    expect(page).to have_content("How to sign your contract")
  end

  it "saves each step server-side and lets the user go back and change an earlier answer" do
    procurement = create(:mis_procurement, user:, completed_steps: [], current_step: "which_school", quoted_at: nil)

    visit mis_requirements_path(procurement)
    choose "Specialist School for Testing"
    click_button "Continue"
    expect(procurement.reload.completed_steps).to eq(%w[which_school])

    visit mis_requirements_path(procurement)
    expect(page).to have_current_path(/pupil-numbers/)

    click_link "Back"
    expect(find_field("Specialist School for Testing")).to be_checked

    visit mis_requirement_step_path(procurement, "contract-length")
    expect(page).to have_current_path(/pupil-numbers/)
  end

  it "returns to the review page after changing an answer from it" do
    procurement = create(:mis_procurement, user:, support_organisation: Support::Organisation.find_by!(urn: "100253"), quoted_at: nil)

    visit mis_review_path(procurement)
    click_link "Change contract term"
    choose "5 years"
    click_button "Continue"

    expect(page).to have_current_path(/mis\/review/)
    expect(page).to have_content("5 years")
  end

  it "uses matching pupil tables when reviewing and editing pupil numbers" do
    procurement = create(:mis_procurement, user:, pupil_count: 300, support_organisation: Support::Organisation.find_by!(urn: "100253"))

    visit mis_requirement_step_path(procurement, "confirm-pupil-numbers")
    within ".mis-pupil-numbers-table" do
      expect(page).to have_css("thead th", text: "Pupil number", exact_text: true)
      expect(page).to have_css("tbody td:first-child", text: "Specialist School for Testing")
      expect(page).to have_css("tbody td:nth-child(2)", text: "300 pupils")
      expect(page).to have_css("tbody td:nth-child(3) a", text: "Change")
    end

    click_link "Change pupil number for Specialist School for Testing"
    within ".mis-pupil-numbers-table" do
      expect(page).to have_css("thead th", text: "Pupil number", exact_text: true)
      expect(page).to have_css("tbody td:first-child", text: "Specialist School for Testing")
      within "tbody td:nth-child(2)" do
        fill_in "Number of pupils at Specialist School for Testing", with: "450"
      end
    end
    click_button "Continue"

    expect(page).to have_current_path(mis_requirement_step_path(procurement, "confirm-pupil-numbers"))
    expect(page).to have_css(".mis-pupil-numbers-table tbody td:nth-child(2)", text: "450 pupils")
    expect(procurement.reload.pupil_count).to eq(450)
  end

  it "saves and resumes award steps with working back navigation", :js do
    procurement = create(:mis_procurement, user:)
    Mis::CalculateQuotes.new(procurement).call

    visit mis_buying_route_path(procurement)
    choose "Direct award"
    click_button "Select this offer"
    choose "Prototype MIS supplier A"
    click_button "Continue"
    expect(page).to have_content("When will your new MIS contract start?")

    click_link "Back"
    expect(find_field("Prototype MIS supplier A")).to be_checked
    click_button "Continue"
    fill_in "Day", with: "31"
    fill_in "Month", with: "2"
    fill_in "Year", with: "2027"
    choose "Yes, they can meet these dates"
    click_button "Continue"
    expect(page).to have_css(".govuk-error-summary", text: "Enter a valid contract start date")
    expect(find_field("Day").value).to eq("31")

    fill_in "Day", with: "1"
    fill_in "Month", with: "9"
    click_button "Continue"
    expect(page).to have_content("Who will lead the implementation of your new MIS?")
    visit mis_award_details_path(procurement)
    expect(page).to have_current_path(mis_award_step_path(procurement, "implementation-contact"))
    fill_in "Contact name", with: "Alex Example"
    fill_in "Email address", with: "alex@example.test"
    click_button "Continue"
    expect(page).to have_content("What is your current MIS contract value?")
    click_button "Continue"
    expect(page).to have_content("Review your contract documents")
    expect(procurement.reload.award).to be_ready_for_documents
  end

  it "shows a prototype tender-pack summary for a buyer-run further competition" do
    procurement = create(:mis_procurement, user:, quoted_at: Time.current)
    procurement.quotes.create!(supplier: "Prototype MIS supplier A", total: 1_000, breakdown: { prototype_only: true })
    procurement.create_award!(route: :further_competition, completed_steps: %w[buying_route], current_step: "further_competition")

    visit mis_further_competition_path(procurement)
    choose "Run my own further competition"
    click_button "Continue"

    expect(page).to have_content("Download your further competition tender pack")
    expect(page).to have_content("not an approved tender pack")
    expect(page).to have_link("Download tender pack")
    expect(page).to have_css("ul.govuk-list.govuk-list--bullet.govuk-\\!-margin-left-4")
  end

  it "simulates a successful DfE support request without creating a real case", :js do
    procurement = create(:mis_procurement, user:, quoted_at: Time.current)
    procurement.quotes.create!(supplier: "Prototype MIS supplier A", total: 1_000, breakdown: { prototype_only: true })
    procurement.create_award!(route: :further_competition, completed_steps: %w[buying_route], current_step: "further_competition")

    expect {
      visit mis_further_competition_path(procurement)
      expect(page).to have_css("label.govuk-radios__label.govuk-label--s", count: 2)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('.govuk-radios__label')).fontWeight")).to eq("700")
      choose "Get DfE procurement support"
      click_button "Continue"
      expect(page).to have_content("Request DfE support with your further competition")
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#main-content ul.govuk-list--bullet')).marginLeft")).to eq("20px")
      click_button "Request DfE support"
      expect(page).to have_css("h1", text: "Request received", exact_text: true)
    }.not_to change(Support::Case, :count)

    expect(page).to have_css(".govuk-panel--confirmation h2", text: "Further competition", exact_text: true)
    expect(page).to have_content("We've received your request for DfE support with a further competition.")
    expect(page).to have_content("No request has been sent to DfE.")
    expect(page).to have_link("Finish", href: "#")
    reference = find(".govuk-panel__body strong").text

    visit mis_award_details_path(procurement)
    expect(page).to have_current_path(mis_support_confirmation_path(procurement))
    expect(find(".govuk-panel__body strong").text).to eq(reference)
  end
end
