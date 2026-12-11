require "rails_helper"

describe Frameworks::Framework::Filterable do
  subject(:filterable) { Frameworks::Framework }

  describe "filtering" do
    let(:provider_1) { create(:frameworks_provider) }
    let(:provider_2) { create(:frameworks_provider) }
    let(:category_1) { create(:support_category) }
    let(:category_2) { create(:support_category) }
    let(:e_and_o_lead) { create(:support_agent) }
    let(:proc_ops_lead) { create(:support_agent) }

    before do
      create(:frameworks_framework, name: "DfE Approved - Provider 1", status: :dfe_approved, provider: provider_1, support_category_ids: [category_1.id])
      create(:frameworks_framework, name: "Not Approved - Provider 2", status: :not_approved, provider: provider_2, support_category_ids: [category_2.id])
      create(:frameworks_framework, name: "Cab Approved - Provider 1", status: :cab_approved, provider: provider_1, support_category_ids: [category_1.id])
      create(:frameworks_framework, name: "Evaluating - Provider 1", status: :evaluating, provider: provider_1, support_category_ids: [category_2.id], proc_ops_lead:)
      create(:frameworks_framework, name: "Evaluating - Provider 2", status: :evaluating, provider: provider_2, support_category_ids: [category_1.id], e_and_o_lead:)
    end

    it "filters frameworks by the supplied parameters" do
      filtering_params = { status: %w[dfe_approved] }

      aggregate_failures "filtering by status" do
        expect(filterable.filtering(filtering_params).results.pluck(:name)).to contain_exactly("DfE Approved - Provider 1")
      end

      aggregate_failures "filtering by provider" do
        filtering_params = { provider: [provider_1.id] }
        expect(filterable.filtering(filtering_params).results.pluck(:name)).to contain_exactly("DfE Approved - Provider 1", "Cab Approved - Provider 1", "Evaluating - Provider 1")
      end

      aggregate_failures "filtering by category" do
        filtering_params = { category: [category_2.id] }
        expect(filterable.filtering(filtering_params).results.pluck(:name)).to contain_exactly("Not Approved - Provider 2", "Evaluating - Provider 1")
      end

      aggregate_failures "filtering by E&O lead" do
        filtering_params = { e_and_o_lead: [e_and_o_lead.id] }
        expect(filterable.filtering(filtering_params).results.pluck(:name)).to contain_exactly("Evaluating - Provider 2")
      end

      aggregate_failures "filtering by ProcOps lead" do
        filtering_params = { proc_ops_lead: [proc_ops_lead.id] }
        expect(filterable.filtering(filtering_params).results.pluck(:name)).to contain_exactly("Evaluating - Provider 1")
      end
    end
  end
end
