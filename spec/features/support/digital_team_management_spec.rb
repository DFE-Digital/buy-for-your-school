require "rails_helper"

describe "Digital Team staff management access", :js do
  include_context "with an agent", roles: %w[internal]

  it "can view every management page from the Management tab" do
    visit support_root_path
    click_link "Management"
    expect(page).to have_current_path(support_management_path)

    [
      support_management_agents_path,
      support_management_categories_path,
      support_management_email_templates_path,
      support_management_energy_for_schools_path,
      support_management_sync_frameworks_path,
      support_management_all_cases_surveys_path,
    ].each do |path|
      visit path
      expect(page).not_to have_current_path(cms_not_authorized_path)
    end
  end

  it "can manage agents" do
    visit support_management_agents_path
    expect(page).to have_link("New Agent")
  end

  it "cannot edit other management content" do
    visit support_management_sync_frameworks_path
    click_button I18n.t("support.management.sync_frameworks.sync")
    expect(page).to have_current_path(cms_not_authorized_path)

    visit support_management_email_templates_path
    click_link I18n.t("support.management.email_templates.index.new")
    expect(page).to have_current_path(cms_not_authorized_path)

    visit new_support_management_email_template_path
    expect(page).to have_current_path(cms_not_authorized_path)
  end

  it "can view CEC management pages but cannot edit email templates" do
    visit cec_management_agents_path
    expect(page).not_to have_current_path(cms_not_authorized_path)

    visit cec_management_email_templates_index_path
    click_link I18n.t("support.management.email_templates.index.new")
    expect(page).to have_current_path(cms_not_authorized_path)

    visit cec_new_management_email_template_path
    expect(page).to have_current_path(cms_not_authorized_path)
  end
end
