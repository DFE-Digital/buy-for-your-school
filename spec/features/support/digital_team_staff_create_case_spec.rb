require "rails_helper"

describe "Digital Team staff creating a case" do
  include_context "with an agent", roles: %w[internal]

  it "sees the create case button and is sent to the not authorised page" do
    visit support_cases_path

    click_button "Create a new case"

    expect(page).to have_current_path(cms_not_authorized_path)
    expect(CaseRequest.count).to eq(0)
  end
end
