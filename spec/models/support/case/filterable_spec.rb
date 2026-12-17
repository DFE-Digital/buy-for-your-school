describe Support::Case::Filterable do
  subject(:filterable) { Support::Case }

  let(:ict_tower) { create(:support_tower, title: "ICT") }
  let(:catering_cat) { create(:support_category, title: "Catering") }
  let(:it_cat) { create(:support_category, title: "IT", tower: ict_tower) }
  let(:agent) { create(:support_agent, first_name: "Example Support Agent") }

  before do
    create_list(:support_case, 10)
    create(:support_case, category: it_cat, organisation: nil)
    create(:support_case, category: catering_cat, state: :closed, ref: "999888")
    create(:support_case, category: catering_cat, state: :on_hold, agent:)
  end

  describe ".filtered_by" do
    it "filters cases using the supplied parameters" do
      aggregate_failures "excludes closed cases by default" do
        filtering_params = { category: [catering_cat.id] }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.state).to eql("on_hold")
      end

      aggregate_failures "filters by category" do
        filtering_params = { category: [it_cat.id] }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.category.title).to eql("IT")
      end

      aggregate_failures "filters by state" do
        filtering_params = { state: %i[closed on_hold] }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(2)
        expect(results.pluck(:state)).to match_array(%w[closed on_hold])
      end

      aggregate_failures "filters by agent" do
        filtering_params = { agent: [agent.id] }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.agent.first_name).to eql("Example Support Agent")
      end

      aggregate_failures "filters by tower" do
        filtering_params = { tower: [ict_tower.id] }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.category.tower_title).to eql("ICT")
      end

      aggregate_failures "filters by organisation presence" do
        filtering_params = { has_org: false }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.category.tower_title).to eql("ICT")
      end

      aggregate_failures "search includes matching closed cases" do
        filtering_params = { search_term: "999888" }
        results = filterable.filtered_by(filtering_params)

        expect(results.count).to be(1)
        expect(results.first.state).to eql("closed")
      end
    end
  end
end
