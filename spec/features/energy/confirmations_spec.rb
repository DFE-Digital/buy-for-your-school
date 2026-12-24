require "rails_helper"

describe "School selection", :js do
  include_context "with energy suppliers"

  before do
    Current.user = user
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)
  end

  specify "Information submitted screen" do
    visit energy_case_confirmation_path(case_id: case_organisation.energy_onboarding_case_id)
    expect(page).to have_text("Information submitted")
    expect(page).to have_text("We've sent a confirmation email to #{onboarding_case.support_case&.email} containing a copy of this form and information about what happens next.")
    expect(page).to have_text("Depending on your contract's end date, you may be placed on an interim rate to ensure continued supply to your school.")
    expect(page).to have_text("Check your current contract's termination terms and notice period to find out how much notice you need to provide to switch suppliers. You must provide notice to your current supplier in writing. DfE cannot do this for you.")
  end

  specify "Giving feedback from the Information submitted screen" do
    visit energy_case_confirmation_path(case_id: case_organisation.energy_onboarding_case_id)
    expect(page).not_to have_link("Switch another school")

    click_link "What did you think of this service?"
    expect(page).to have_text("Get help buying for schools feedback")
    expect(page).to have_text("Thank you for taking the time to give us your feedback.")

    click_button "Continue"
    expect(page).to have_current_path(%r{/customer_satisfaction_surveys/.*/recommendation_likelihood/edit})
  end
end
