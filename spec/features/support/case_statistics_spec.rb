RSpec.feature "Case statistics page" do
  include_context "with an agent", roles: %w[global_admin]

  let(:caseworker) { create(:support_agent, first_name: "ProcOps", last_name: "User", roles: %w[procops]) }
  let(:eo_member) { create(:support_agent, first_name: "E&O", last_name: "User", roles: %w[e_and_o]) }
  let(:alumni) { create(:support_agent, first_name: "Ex", last_name: "Caseworker", roles: %w[]) }
  let(:tower_names) { ["Energy & Utilities", "FM & Catering", "ICT", "Services"] }
  let(:towers) { tower_names.index_with { |title| Support::Tower.find_or_create_by!(title:) } }
  let(:category) { create(:support_category, title: "Books", tower: towers.fetch("Services")) }
  let(:substage_need) { create(:support_procurement_stage, key: "need", title: "Need", stage: "0") }
  let(:substage_stage_3_approval) { create(:support_procurement_stage, key: "stage_3_approval", title: "Stage 3 Approval", stage: "3") }

  before do
    case_attributes = [
      { state: "initial", support_level: "L1", procurement_stage: substage_need, category: },
      { state: "opened", support_level: "L2", procurement_stage: nil, category: },
      { state: "on_hold", support_level: "L3", procurement_stage: substage_stage_3_approval, category: nil },
      { state: "initial", support_level: "L4", procurement_stage: substage_need, category: nil },
      { state: "on_hold", support_level: "L5", procurement_stage: substage_need, category: },
      { state: "initial", support_level: nil, procurement_stage: substage_stage_3_approval, category: },
      { state: "resolved", support_level: "L5", procurement_stage: substage_need, category: },
    ]

    [caseworker, eo_member, alumni, nil].each do |assigned_agent|
      case_attributes.each do |attributes|
        create(:support_case, **attributes, agent: assigned_agent)
      end
    end

    allow(Support::Tower).to receive(:unique_towers).and_return(towers.values)
    visit support_case_statistics_path
  end

  it "shows case statistics and provides the CSV download" do
    aggregate_failures("overview") do
      expect(all(".govuk-tabs__list-item", visible: true).count).to eq(3)
      expect(find(".govuk-tabs__list-item--selected")).to have_text "Overview by Person"
      within(".case-overview", text: "Live cases") { expect(page).to have_content("24") }
      within(".case-overview", text: "Open") { expect(page).to have_content("4") }
      within(".case-overview", text: "On hold") { expect(page).to have_content("8") }
      within(".case-overview", text: "New") { expect(page).to have_content("12") }
    end

    aggregate_failures("Overview by Person") do
      expect(page).to have_text "Live cases by status"
      expect(page).to have_text "Live cases by level"
      person_status_rows = all(".overview-by-status .govuk-table__row")
      expect(person_status_rows[1]).to have_text "ProcOps User"
      expect(person_status_rows[1].all(".result-value").map(&:text)).to eq(%w[6 1 2 3])
      expect(person_status_rows[2]).to have_text "FORMER STAFF"
      expect(person_status_rows[2].all(".result-value").map(&:text)).to eq(%w[12 2 4 6])
      expect(person_status_rows[3]).to have_text "UNASSIGNED"
      expect(person_status_rows[3].all(".result-value").map(&:text)).to eq(%w[6 1 2 3])

      person_level_rows = all(".overview-by-level .govuk-table__row")
      expect(person_level_rows[1]).to have_text "ProcOps User"
      expect(person_level_rows[1].all(".result-value").map(&:text)).to eq(%w[1 1 1 1 1 0 0 1])
      expect(person_level_rows[2]).to have_text "FORMER STAFF"
      expect(person_level_rows[2].all(".result-value").map(&:text)).to eq(%w[2 2 2 2 2 0 0 2])
      expect(person_level_rows[3]).to have_text "UNASSIGNED"
      expect(person_level_rows[3].all(".result-value").map(&:text)).to eq(%w[1 1 1 1 1 0 0 1])
    end

    aggregate_failures("Overview by Stage") do
      expect(page).to have_text "Live cases by top-level stage"
      expect(page).to have_text "Live cases by sub-stage for Stage 0"
      expect(page).to have_text "Live cases by sub-stage for Stage 3"
      stage_rows = all(".overview-by-stage .govuk-table__row")
      expect(stage_rows[0].all(".result-value").map(&:text)).to eq(%w[0 3 Unspecified])
      expect(stage_rows[1]).to have_text "ProcOps User"
      expect(stage_rows[1].all(".result-value").map(&:text)).to eq(%w[3 2 1])
      expect(stage_rows[2]).to have_text "FORMER STAFF"
      expect(stage_rows[2].all(".result-value").map(&:text)).to eq(%w[6 4 2])
      expect(stage_rows[3]).to have_text "UNASSIGNED"
      expect(stage_rows[3].all(".result-value").map(&:text)).to eq(%w[3 2 1])

      stage_0_rows = all(".overview-by-substage-for-stage-0 .govuk-table__row")
      expect(stage_0_rows[0]).to have_text "Need"
      expect(stage_0_rows[1]).to have_text "ProcOps User"
      expect(stage_0_rows[1].all(".result-value").map(&:text)).to eq(%w[3])
      expect(stage_0_rows[2]).to have_text "FORMER STAFF"
      expect(stage_0_rows[2].all(".result-value").map(&:text)).to eq(%w[6])
      expect(stage_0_rows[3]).to have_text "UNASSIGNED"
      expect(stage_0_rows[3].all(".result-value").map(&:text)).to eq(%w[3])

      stage_3_rows = all(".overview-by-substage-for-stage-3 .govuk-table__row")
      expect(stage_3_rows[0]).to have_text "Stage 3 Approval"
      expect(stage_3_rows[1]).to have_text "ProcOps User"
      expect(stage_3_rows[1].all(".result-value").map(&:text)).to eq(%w[2])
      expect(stage_3_rows[2]).to have_text "FORMER STAFF"
      expect(stage_3_rows[2].all(".result-value").map(&:text)).to eq(%w[4])
      expect(stage_3_rows[3]).to have_text "UNASSIGNED"
      expect(stage_3_rows[3].all(".result-value").map(&:text)).to eq(%w[2])
    end

    aggregate_failures("Overview by Category") do
      expect(page).to have_text "Live triage cases (levels 1 - 3)"
      expect(page).to have_text "Live category cases (levels 1 - 5)"
      triage_rows = all(".overview-by-triage .govuk-table__row")
      expect(triage_rows[1]).to have_text "ProcOps User"
      expect(triage_rows[1].all(".result-value").map(&:text)).to eq(%w[1 1 1])
      expect(triage_rows[2]).to have_text "FORMER STAFF"
      expect(triage_rows[2].all(".result-value").map(&:text)).to eq(%w[2 2 2])
      expect(triage_rows[3]).to have_text "UNASSIGNED"
      expect(triage_rows[3].all(".result-value").map(&:text)).to eq(%w[1 1 1])

      category_rows = all(".overview-by-category .govuk-table__row")
      expect(category_rows[0].all(".result-value").map(&:text)).to eq([*tower_names, "No Tower"])
      expect(category_rows[1]).to have_text "ProcOps User"
      expect(category_rows[1].all(".result-value").map(&:text)).to eq(%w[0 0 0 4 2])
      expect(category_rows[2]).to have_text "FORMER STAFF"
      expect(category_rows[2].all(".result-value").map(&:text)).to eq(%w[0 0 0 8 4])
      expect(category_rows[3]).to have_text "UNASSIGNED"
      expect(category_rows[3].all(".result-value").map(&:text)).to eq(%w[0 0 0 4 2])
    end

    aggregate_failures("CSV download") do
      expect(page).to have_link "Download Cases CSV", class: "govuk-button", href: support_case_statistics_path(format: :csv)
      click_on "Download Cases CSV"
      expect(page.response_headers["Content-Type"]).to eq "text/csv"
      expect(page.response_headers["Content-Disposition"]).to match(/^attachment/)
      expect(page.response_headers["Content-Disposition"]).to match(/filename="case_data.csv"/)
    end
  end
end
