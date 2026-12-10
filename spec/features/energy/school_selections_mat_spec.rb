require "rails_helper"

describe "School selection for trusts", :js do
  let(:user) { create(:user, :many_supported_schools_and_groups) }
  let(:mat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::MAT_CODE) }
  let(:sat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE) }

  before do
    Current.user = user
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)

    create(:support_organisation, urn: 100_253)
    create(:support_establishment_group, uid: 2314, establishment_group_type: mat_type)
    create(:support_organisation, name: "St. Trinians", trust_code: 2314)
    create(:support_organisation, name: "Hogwarts", trust_code: 2314)
  end

  def select_organisation(name)
    visit energy_school_selection_path

    expect(page).to have_text("Which school or trust are you buying for?")
    click_button "Continue"

    choose name
    click_button "Continue"
  end

  context "when a MAT is selected" do
    it "directs the user to the register your interest route" do
      select_organisation("Testing Multi Academy Trust")

      expect(page).to have_text("Service only available for individual schools")
    end
  end

  context "when a SAT is selected" do
    let!(:sat) { create(:support_establishment_group, uid: 2315, establishment_group_type: sat_type) }

    context "and its school can be identified" do
      let!(:sat_school) { create(:support_organisation, name: "SAT School", trust_code: sat.uid) }

      it "continues the digital journey for the SAT school" do
        select_organisation("New Academy Trust")

        expect(page).to have_current_path(school_type_energy_authorisation_path(id: sat_school.urn, type: "single", trust_uid: sat.uid))
        expect(page).to have_text("Are you authorised to switch energy suppliers for these schools?")
      end
    end

    context "and its school cannot be identified" do
      it "does not continue the digital journey" do
        select_organisation("New Academy Trust")

        expect(page).to have_text("Service only available for individual schools")
      end
    end
  end

  context "when a school within a SAT is selected" do
    before do
      create(:support_establishment_group, uid: 2315, establishment_group_type: sat_type)
      create(:support_organisation, urn: 100_254, name: "Greendale Academy for Bright Sparks", trust_code: 2315)
    end

    it "continues the digital journey for the school" do
      select_organisation("Greendale Academy for Bright Sparks")

      expect(page).to have_current_path(school_type_energy_authorisation_path(id: "100254", type: "single"))
      expect(page).to have_text("Are you authorised to switch energy suppliers for these schools?")
    end
  end
end
