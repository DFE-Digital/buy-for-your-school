require "rails_helper"

describe Support::Case::Sortable do
  let(:ascending) { "ASC" }
  let(:descending) { "DESC" }

  describe ".sorted_by" do
    it "takes the given field and sort order and calls the named scope for that field" do
      ascending_result = double("ascending_result")
      descending_result = double("descending_result")

      allow(Support::Case).to receive(:sort_by_last_updated).with("ASC").and_return(ascending_result)
      allow(Support::Case).to receive(:sort_by_last_updated).with("DESC").and_return(descending_result)

      expect(Support::Case.sorted_by(sort: { last_updated: "ascending" })).to eq(ascending_result)
      expect(Support::Case.sorted_by(sort: { last_updated: "descending" })).to eq(descending_result)
      expect(Support::Case.sorted_by(sort_by: "last_updated", sort_order: "ascending")).to eq(ascending_result)
      expect(Support::Case.sorted_by(sort_by: "last_updated", sort_order: "descending")).to eq(descending_result)
    end
  end

  describe "scopes" do
    before do
      cat_e = create(:support_category, title: "E-cat")
      create(:support_case, :opened, ref: "000500", action_required: true, value: 14_504.22, organisation: create(:support_organisation, name: "A-org"), category: create(:support_category, title: "A-cat"), agent: create(:support_agent, first_name: "Avery", last_name: "Jones"), new_contract: create(:support_new_contract, started_at: "2024-05-01"))
      create(:support_case, :opened, ref: "000501", action_required: false, value: 26.99, organisation: create(:support_organisation, name: "B-org"), category: create(:support_category, title: "B-cat"), agent: create(:support_agent, first_name: "Brooke", last_name: "Davis"), new_contract: create(:support_new_contract, started_at: "2024-06-01"))
      create(:support_case, :on_hold, ref: "000502", action_required: true, value: 56_228.00, organisation: create(:support_establishment_group, name: "C-org"), category: create(:support_category, title: "C-cat"), agent: create(:support_agent, first_name: "Chloe", last_name: "Hernandez"), new_contract: create(:support_new_contract, started_at: "2024-07-01"))
      create(:support_case, :on_hold, ref: "000503", action_required: true, value: 50_000.40, organisation: create(:support_establishment_group, name: "D-org"), category: create(:support_category, title: "D-cat"), agent: create(:support_agent, first_name: "Daisy", last_name: "Carter"), new_contract: create(:support_new_contract, started_at: "2024-04-01"))
      create(:support_case, :initial, ref: "000504", action_required: false, value: 576.50, organisation: create(:support_organisation, name: "E-org"), category: cat_e, agent: create(:support_agent, first_name: "Emma", last_name: "Lee"), new_contract: create(:support_new_contract))
      create(:support_case, :initial, ref: "000505", action_required: true, value: 1_034.05, organisation: create(:support_organisation, name: "F-org"), category: cat_e, agent: create(:support_agent, first_name: "Faith", last_name: "Rodriguez"), new_contract: create(:support_new_contract, started_at: "2025-01-01"))
      create(:support_case, :closed, ref: "000506", action_required: false, value: 900.00, organisation: create(:support_establishment_group, name: "G-org"), category: create(:support_category, title: "F-cat"), agent: create(:support_agent, first_name: "Grace", last_name: "Patel"), new_contract: create(:support_new_contract, started_at: "2025-02-01"))
      create(:support_case, :closed, ref: "000507", action_required: false, value: 125_899.00, organisation: create(:support_organisation, name: "H-org"), category: create(:support_category, title: "G-cat"), agent: create(:support_agent, first_name: "Harper", last_name: "Sims"), new_contract: create(:support_new_contract))
      create(:support_case, :resolved, ref: "000508", action_required: false, value: nil, organisation: create(:support_organisation, name: "I-org"), category: create(:support_category, title: "H-cat"), agent: create(:support_agent, first_name: "Harper", last_name: "Kim"), new_contract: create(:support_new_contract))
      create(:support_case, :resolved, ref: "000509", action_required: true, value: 2.50, organisation: create(:support_establishment_group, name: "I-org"), category: create(:support_category, title: "I-cat"), agent: create(:support_agent, first_name: "Isabella", last_name: "Singh"), new_contract: create(:support_new_contract))
    end

    it "orders results correctly" do
      aggregate_failures "sort_by_action ascending" do
        # Cases are listed in the following order:
        # - Everything else
        # - Resolved
        # - On hold
        # - Open
        # - New / Initial
        # - Action
        results = Support::Case.sort_by_action(ascending).pluck(:ref)
        expect(results).to eq(%w[000504 000501 000508 000507 000506 000505 000500 000503 000502 000509])
      end

      aggregate_failures "sort_by_action descending" do
        # Cases are listed in the following order:
        # - Action
        # - New / Initial
        # - Open
        # - On hold
        # - Resolved
        # - Everything else
        results = Support::Case.sort_by_action(descending).pluck(:ref)
        expect(results).to eq(%w[000505 000500 000503 000502 000509 000504 000501 000508 000507 000506])
      end

      aggregate_failures "sort_by_ref ascending" do
        results = Support::Case.sort_by_ref(ascending).pluck(:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000504 000505 000506 000507 000508 000509])
      end

      aggregate_failures "sort_by_ref descending" do
        results = Support::Case.sort_by_ref(descending).pluck(:ref)
        expect(results).to eq(%w[000509 000508 000507 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_organisation_name ascending" do
        results = Support::Case.sort_by_organisation_name(ascending).pluck(:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000504 000505 000506 000507 000509 000508])
      end

      aggregate_failures "sort_by_organisation_name descending" do
        results = Support::Case.sort_by_organisation_name(descending).pluck(:ref)
        expect(results).to eq(%w[000509 000508 000507 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_subcategory ascending" do
        results = Support::Case.sort_by_subcategory(ascending).pluck(:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000505 000504 000506 000507 000508 000509])
      end

      aggregate_failures "sort_by_subcategory descending" do
        results = Support::Case.sort_by_subcategory(descending).pluck(:ref)
        expect(results).to eq(%w[000509 000508 000507 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_agent ascending" do
        results = Support::Case.sort_by_agent(ascending).pluck(:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000504 000505 000506 000508 000507 000509])
      end

      aggregate_failures "sort_by_agent descending" do
        results = Support::Case.sort_by_agent(descending).pluck(:ref)
        expect(results).to eq(%w[000509 000507 000508 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_last_updated ascending" do
        results = Support::Case.sort_by_last_updated(ascending).map(&:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000504 000505 000506 000507 000508 000509])
      end

      aggregate_failures "sort_by_last_updated descending" do
        results = Support::Case.sort_by_last_updated(descending).map(&:ref)
        expect(results).to eq(%w[000509 000508 000507 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_received ascending" do
        results = Support::Case.sort_by_received(ascending).pluck(:ref)
        expect(results).to eq(%w[000500 000501 000502 000503 000504 000505 000506 000507 000508 000509])
      end

      aggregate_failures "sort_by_received descending" do
        results = Support::Case.sort_by_received(descending).pluck(:ref)
        expect(results).to eq(%w[000509 000508 000507 000506 000505 000504 000503 000502 000501 000500])
      end

      aggregate_failures "sort_by_state ascending" do
        results = Support::Case.sort_by_state(ascending).pluck(:ref)
        expect(results).to eq(%w[000507 000506 000509 000508 000503 000502 000501 000500 000505 000504])
      end

      aggregate_failures "sort_by_state descending" do
        results = Support::Case.sort_by_state(descending).pluck(:ref)
        expect(results).to eq(%w[000505 000504 000501 000500 000503 000502 000509 000508 000507 000506])
      end

      aggregate_failures "sort_by_value ascending" do
        results = Support::Case.sort_by_value(ascending).pluck(:ref)
        expect(results).to eq(%w[000509 000501 000504 000506 000505 000500 000503 000502 000507 000508])
      end

      aggregate_failures "sort_by_value descending" do
        results = Support::Case.sort_by_value(descending).pluck(:ref)
        expect(results).to eq(%w[000508 000507 000502 000503 000500 000505 000506 000504 000501 000509])
      end

      aggregate_failures "sort_by_contract_start_date ascending" do
        results = Support::Case.sort_by_contract_start_date(ascending).map(&:ref)
        # Dated records should appear first in date order, NULL records last (in any order)
        expect(results.first(6)).to eq(%w[000503 000500 000501 000502 000505 000506])
        expect(results.last(4)).to match_array(%w[000504 000507 000508 000509])
      end

      aggregate_failures "sort_by_contract_start_date descending" do
        results = Support::Case.sort_by_contract_start_date(descending).map(&:ref)
        # NULL records appear first (in any order), dated records last in reverse date order
        expect(results.first(4)).to match_array(%w[000504 000507 000508 000509])
        expect(results.last(6)).to eq(%w[000506 000505 000502 000501 000500 000503])
      end
    end
  end
end
