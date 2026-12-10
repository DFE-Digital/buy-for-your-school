class AddSelectedTrustTypeToEnergyOnboardingCaseOrganisations < ActiveRecord::Migration[8.1]
  def change
    # The type of trust (e.g. SAT) the user selected at the start of the journey; nil when they selected a school
    add_column :energy_onboarding_case_organisations, :selected_trust_type, :integer
  end
end
