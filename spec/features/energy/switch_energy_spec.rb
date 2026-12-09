require "rails_helper"

describe "User can update energy type", :js do
  include_context "with energy suppliers"
  specify "Verify the single school fuel selection" do
    Current.user = user
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)

    visit energy_case_switch_energy_path(onboarding_case, case_organisation)

    expect(page).to have_text("Are you switching electricity, gas or both?")
    expect(page).to have_text("Electricity only")
    expect(page).to have_text("Gas only")
    expect(page).to have_text("Gas and electricity")
    expect(page).not_to have_link("Discard and go to task list", href: energy_case_tasks_path(case_id: onboarding_case.id))

    choose "Gas and electricity"

    click_button "Save and continue"

    create(:energy_gas_meter, :with_valid_data, energy_onboarding_case_organisation_id: case_organisation.id)

    expect(Energy::GasMeter.where(energy_onboarding_case_organisation_id: case_organisation.id).count).to be(1)

    visit energy_case_switch_energy_path(onboarding_case, case_organisation)

    choose "Electricity only"

    expect {
      click_button "Save and continue"
    }.to change {
      Energy::GasMeter.where(energy_onboarding_case_organisation_id: case_organisation.id).count
    }.from(1).to(0)

    create(:energy_electricity_meter, :with_valid_data, energy_onboarding_case_organisation_id: case_organisation.id)

    expect(Energy::ElectricityMeter.where(energy_onboarding_case_organisation_id: case_organisation.id).count).to be(1)

    visit energy_case_switch_energy_path(onboarding_case, case_organisation)

    choose "Gas only"

    expect {
      click_button "Save and continue"
    }.to change {
      Energy::ElectricityMeter.where(energy_onboarding_case_organisation_id: case_organisation.id).count
    }.from(1).to(0)
  end

  context "when the school is in a Single Academy Trust" do
    let(:sat) { create(:support_establishment_group, name: "Sunny Single Academy Trust", establishment_group_type: create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE)) }
    let(:support_organisation) { create(:support_organisation, urn: 100_253, name: "Sunny Primary School", trust_code: sat.uid) }
    let(:case_organisation) { create(:energy_onboarding_case_organisation, onboarding_case:, onboardable: support_organisation, selected_trust_type:) }

    [:sat, nil].each do |trust_type|
      context "when the user selected #{trust_type ? 'the SAT' : 'the school within the SAT'}" do
        let(:selected_trust_type) { trust_type }

        specify "the SAT name is shown instead of the school name" do
          Current.user = user
          user_exists_in_dfe_sign_in(user:)
          user_is_signed_in(user:)

          visit energy_case_switch_energy_path(onboarding_case, case_organisation)

          expect(page).to have_css(".govuk-caption-l", text: "Sunny Single Academy Trust")
          expect(page).not_to have_text("Sunny Primary School")
        end
      end
    end
  end
end
