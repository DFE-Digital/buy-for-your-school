require "rails_helper"

describe "Digital Team can view the Frameworks portal but not change it" do
  include_context "with an agent", roles: %w[internal]

  let(:framework) { create(:frameworks_framework) }
  let(:evaluation) { create(:frameworks_evaluation, framework:) }
  let(:provider) { create(:frameworks_provider) }
  let(:provider_contact) { create(:frameworks_provider_contact, provider:) }

  it "can view evaluation, framework, provider and contact pages" do
    visit frameworks_evaluations_path
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit frameworks_evaluation_path(evaluation)
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit frameworks_framework_path(create(:frameworks_framework))
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit frameworks_provider_path(provider)
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit frameworks_provider_contact_path(provider_contact)
    expect(page).not_to have_current_path(cms_not_authorized_path)
  end

  it "sees edit links but is sent to the not authorised page when following them" do
    visit frameworks_evaluation_path(evaluation)
    click_link "Quick edit"
    expect(page).to have_current_path(cms_not_authorized_path)
  end

  it "shows the not authorised page, not missing content, when following Edit Framework", :js do
    visit frameworks_framework_path(framework)
    click_link "Edit Framework"
    expect(page).to have_current_path(cms_not_authorized_path)
    expect(page).not_to have_text("Content missing")
  end

  it "is sent to the not authorised page for frameworks writes" do
    [
      new_frameworks_evaluation_path,
      edit_frameworks_evaluation_path(evaluation),
      edit_frameworks_evaluation_quick_edit_path(evaluation),
      new_frameworks_framework_path,
      edit_frameworks_framework_path(framework),
      edit_frameworks_framework_categorisations_path(framework),
      new_frameworks_provider_path,
      edit_frameworks_provider_path(provider),
      new_frameworks_provider_contact_path,
      edit_frameworks_provider_contact_path(provider_contact),
    ].each do |path|
      visit path
      expect(page).to have_current_path(cms_not_authorized_path), "expected #{path} to be blocked"
    end
  end

  it "can view the frameworks activity log but cannot upload a register" do
    visit frameworks_management_activity_log_path
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit new_frameworks_management_register_upload_path
    expect(page).to have_current_path(cms_not_authorized_path)
  end
end
