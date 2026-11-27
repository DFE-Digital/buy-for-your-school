require "rails_helper"

describe "Switch energy authorisation", :js do
  let(:support_organisation) { create(:support_organisation, urn: 100_253) }
  let(:user) { create(:user, :many_supported_schools_and_groups) }
  let(:category) { create(:support_category, title: "DfE Energy for Schools service") }
  let(:mailer_double) { instance_double(Energy::Emails::OnboardingFormStartedMailer, call: true) }

  before do
    allow(Support::Category).to receive(:find_by).with(title: "DfE Energy for Schools service").and_return(category)
    allow(Energy::Emails::OnboardingFormStartedMailer).to receive(:new).and_return(mailer_double)
  end

  specify "Are you authorised to switch energy suppliers" do
    Current.user = user
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)

    visit school_type_energy_authorisation_path(id: support_organisation.urn, type: "single")

    expect(page).to have_text("Are you authorised to switch energy suppliers for these schools?")

    click_link "Continue"

    expect(page).to have_text("Are you switching electricity, gas or both?")

    kase = Support::Case.last
    expect(kase.first_name).to eq("first_name")
    expect(kase.last_name).to eq("last_name")
    expect(kase.email).to eq("test@test")
    expect(kase.source).to eq("energy_onboarding")
    expect(kase.support_level).to eq("L7")
    expect(kase.category_id).to eq(category.id)
    expect(kase.organisation).to eq(support_organisation)
    expect(kase.state).to eq("on_hold")

    interaction = Support::Interaction.last
    expect(interaction.case_id).to eq(kase.id)
    expect(interaction.body).to eq("DfE Energy support case created")

    onboarding_case = Energy::OnboardingCase.last
    expect(onboarding_case.are_you_authorised).to be true
    expect(onboarding_case.support_case).to eq(kase)

    onboarding_case_org = Energy::OnboardingCaseOrganisation.last
    expect(onboarding_case_org.onboarding_case).to eq(onboarding_case)
    expect(onboarding_case_org.onboardable).to eq(support_organisation)

    expect(Support::Case.count).to eq(1)
    visit school_type_energy_authorisation_path(id: support_organisation.urn, type: "single")
    expect(page).to have_current_path(energy_case_switch_energy_path(case_id: onboarding_case.id))

    onboarding_case_org.update!(switching_energy_type: "electricity")
    visit school_type_energy_authorisation_path(id: support_organisation.urn, type: "single")
    expect(page).to have_current_path(energy_case_tasks_path(case_id: onboarding_case.id))

    kase.update!(state: "closed")
    visit school_type_energy_authorisation_path(id: support_organisation.urn, type: "single")
    expect(page).to have_text("Are you authorised to switch energy suppliers for these schools?")
    click_link "Continue"
    expect(page).to have_text("Are you switching electricity, gas or both?")
    expect(Support::Case.count).to eq(2)

    kase.update!(state: "on_hold")
    visit school_type_energy_authorisation_path(id: support_organisation.urn, type: "single")
    expect(page).to have_link("click here to email support")

    email_link = find_link("click here to email support")
    decoded_href = URI.decode_www_form_component(email_link[:href])
    expect(decoded_href).to include("Help request: School #1 - multiple concurrent Energy for Schools applications")
  end

  describe "recording the type of trust the user selected" do
    let(:sat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE) }
    let(:sat) { create(:support_establishment_group, uid: "2315", establishment_group_type: sat_type) }
    let(:sat_school) { create(:support_organisation, trust_code: sat.uid) }

    before do
      Current.user = user
      user_exists_in_dfe_sign_in(user:)
      user_is_signed_in(user:)
    end

    def authorise(**params)
      visit school_type_energy_authorisation_path(type: "single", **params)
      click_link "Continue"
      expect(page).to have_text("Are you switching electricity, gas or both?")
      Energy::OnboardingCaseOrganisation.last
    end

    it "shows the SAT name when the SAT was selected, otherwise the school name" do
      visit school_type_energy_authorisation_path(id: sat_school.urn, type: "single", trust_uid: sat.uid)
      expect(page).to have_css(".govuk-caption-l", text: sat.name)

      visit school_type_energy_authorisation_path(id: sat_school.urn, type: "single")
      expect(page).to have_css(".govuk-caption-l", text: sat_school.name)
    end

    it "is SAT when the SAT was selected" do
      expect(authorise(id: sat_school.urn, trust_uid: sat.uid)).to be_selected_trust_type_sat
    end

    it "is empty when the school within the SAT was selected" do
      expect(authorise(id: sat_school.urn).selected_trust_type).to be_nil
    end

    it "is empty when the given trust is not the school's trust" do
      expect(authorise(id: support_organisation.urn, trust_uid: sat.uid).selected_trust_type).to be_nil
    end
  end
end
