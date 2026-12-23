require "rails_helper"

describe "Digital Team staff views messages without case record write access", :js do
  include_context "with an agent", roles: %w[internal]

  let(:support_case) { create(:support_case) }
  let(:email) { create(:support_email, :inbox, ticket: support_case, subject: "Catering requirements", is_read: true) }

  before do
    create(:support_interaction, :email_from_school,
           body: email.body,
           additional_data: { email_id: email.id },
           case: support_case)

    visit support_case_path(support_case)
    click_link "Messages"
  end

  it "shows the message thread without reply or forward controls" do
    within("#messages-frame") do
      expect(page).to have_content("Catering requirements")
      expect(page).not_to have_content("Content missing")
      expect(page).not_to have_button("Reply with signature")
      expect(page).not_to have_button("Forward with signature")
      expect(page).not_to have_link("Create with template")
    end
  end
end
