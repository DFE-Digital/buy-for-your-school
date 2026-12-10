require "rails_helper"

RSpec.describe Energy::OnboardingCaseOrganisation, type: :model do
  let(:support_case) { create(:support_case) }
  let(:onboarding_case) { create(:onboarding_case, support_case:) }
  let(:onboarding_case_organisation) { create(:energy_onboarding_case_organisation, onboarding_case:) }

  describe "enums" do
    it "defines gas_current_supplier enum with correct values" do
      expect(described_class.gas_current_suppliers).to eq(
        "british_gas" => 0,
        "edf_energy" => 1,
        "eon_next" => 2,
        "scottish_power" => 3,
        "ovo_energy" => 4,
        "octopus_energy" => 5,
        "other" => 6,
      )
    end

    it "defines electric_current_supplier enum with correct values" do
      expect(described_class.electric_current_suppliers).to eq(
        "british_gas" => 0,
        "edf_energy" => 1,
        "eon_next" => 2,
        "scottish_power" => 3,
        "ovo_energy" => 4,
        "octopus_energy" => 5,
        "other" => 6,
      )
    end
  end

  it "updates the updated_at timestamp in Support::Case when OnboardingCaseOrganisation is updated" do
    initial_timestamp = support_case.updated_at

    onboarding_case_organisation.update!(switching_energy_type: :gas_electricity)

    support_case.reload

    expect(support_case.updated_at).to be > initial_timestamp

    updated_timestamp_1 = support_case.updated_at

    onboarding_case_organisation.update!(gas_current_supplier: :british_gas)

    support_case.reload

    expect(support_case.updated_at).to be > updated_timestamp_1
  end

  describe "#education_provider" do
    let(:onboarding_case_organisation) { create(:energy_onboarding_case_organisation, onboarding_case:, onboardable: school) }

    context "when the school is part of a Single Academy Trust" do
      let(:sat) { create(:support_establishment_group, establishment_group_type: create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE)) }
      let(:school) { create(:support_organisation, trust_code: sat.uid) }

      it "is the SAT" do
        expect(onboarding_case_organisation.single_academy_trust).to eq(sat)
        expect(onboarding_case_organisation.education_provider).to eq(sat)
      end
    end

    context "when the school is part of a Multi Academy Trust" do
      let(:mat) { create(:support_establishment_group, establishment_group_type: create(:support_establishment_group_type, code: Support::EstablishmentGroupType::MAT_CODE)) }
      let(:school) { create(:support_organisation, trust_code: mat.uid) }

      it "is the school" do
        expect(onboarding_case_organisation.single_academy_trust).to be_nil
        expect(onboarding_case_organisation.education_provider).to eq(school)
      end
    end

    context "when the school is standalone" do
      let(:school) { create(:support_organisation, trust_code: nil) }

      it "is the school" do
        expect(onboarding_case_organisation.education_provider).to eq(school)
      end
    end
  end

  describe "#display_name" do
    let(:sat) { create(:support_establishment_group, name: "Sunny Single Academy Trust", establishment_group_type: create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE)) }
    let(:school) { create(:support_organisation, name: "Sunny Primary School", trust_code: sat.uid) }
    let(:onboarding_case_organisation) { create(:energy_onboarding_case_organisation, onboarding_case:, onboardable: school, selected_trust_type:) }

    context "when the user selected the SAT" do
      let(:selected_trust_type) { :sat }

      it "is the SAT name" do
        expect(onboarding_case_organisation.display_name).to eq("Sunny Single Academy Trust")
      end
    end

    context "when the user selected the school within the SAT" do
      let(:selected_trust_type) { nil }

      it "is the SAT name" do
        expect(onboarding_case_organisation.display_name).to eq("Sunny Single Academy Trust")
      end
    end

    context "when the school is not in a SAT" do
      let(:school) { create(:support_organisation, name: "Sunny Primary School", trust_code: nil) }
      let(:selected_trust_type) { nil }

      it "is the school name" do
        expect(onboarding_case_organisation.display_name).to eq("Sunny Primary School")
      end
    end
  end
end
