require "rails_helper"

describe "Digital Team portal access" do
  include_context "with an agent", roles: %w[internal]

  it "can see the CEC and Engagement portals" do
    visit cec_root_path
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit engagement_cases_path
    expect(page).not_to have_current_path(cms_not_authorized_path)
  end

  it "sees the create case button but is sent to the not authorised page when using it" do
    visit engagement_cases_path
    click_button "Create a new case"
    expect(page).to have_current_path(cms_not_authorized_path)
  end

  it "is sent to the not authorised page when editing Engagement case requests" do
    case_request = create(:case_request)

    visit edit_engagement_case_request_path(case_request)
    expect(page).to have_current_path(cms_not_authorized_path)
  end

  it "is sent to the not authorised page when creating an Engagement case request" do
    page.driver.post engagement_case_requests_path
    expect(page.driver.browser.last_response.location).to end_with(cms_not_authorized_path)
  end
end
