require "rails_helper"

RSpec.describe Energy::Documents::LetterOfAuthority do
  it_behaves_like "with attachable PDF", "DfE Energy for Schools Letter of Agreement"

  describe "rendered HTML" do
    subject(:html) { described_class.new(onboarding_case:).send(:render_html) }

    let(:support_case) { create(:support_case, organisation: create(:support_organisation)) }
    let(:onboarding_case) { create(:onboarding_case, :submitted, support_case:) }

    it "is signed on behalf of DfE by the DfE contact" do
      expect(html).to include(I18n.t("energy.letter_of_authorisation.signed.signed_by_dfe"))
      expect(html).to include(Energy::DfeContact::FULL_NAME)
    end

    context "when the school is part of a Single Academy Trust" do
      let(:sat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE) }
      let(:sat) { create(:support_establishment_group, name: "Sunny Single Academy Trust", establishment_group_type: sat_type) }
      let(:support_case) { create(:support_case, organisation: create(:support_organisation, name: "Sunny Primary School", trust_code: sat.uid)) }

      it "shows the SAT as the Education Provider and the school as the Site" do
        expect(html).to include("and Sunny Single Academy Trust <b>\"Education Provider\"</b>")
        expect(html).to include("<li>Sunny Primary School, ")
        expect(html).to include(I18n.t("energy.letter_of_authorisation.signed.signed_by_school", school_name: "Sunny Single Academy Trust"))
      end
    end
  end
end
