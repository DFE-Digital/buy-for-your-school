require "rails_helper"

RSpec.describe Mis::SeedPrototypeProcurements do
  let(:user) { create(:user, :one_supported_school) }
  let(:school) { create(:support_organisation, urn: "100253", phase: :primary) }

  it "creates repeatable examples for each route state" do
    first_run = described_class.new(user:, school:).call
    second_run = described_class.new(user:, school:).call

    expect(first_run.map(&:prototype_seed_key)).to eq(described_class::SCENARIOS.keys)
    expect(first_run.map(&:id)).to eq(second_run.map(&:id))
    expect(Mis::Procurement.where(user:, prototype_seed_key: described_class::SCENARIOS.keys).count).to eq(4)
    expect(first_run.map { |procurement| procurement.quotes.count }).to all(eq(3))

    direct_award = first_run.find { |procurement| procurement.prototype_seed_key == "direct-award" }.award
    expect(direct_award).to have_attributes(route: "direct_award", completed_at: be_present, current_step: "contract_documents")
    expect(direct_award).to be_ready_for_documents
    expect(direct_award.quote.procurement_id).to eq(direct_award.procurement_id)

    competition = first_run.find { |procurement| procurement.prototype_seed_key == "buyer-further-competition" }.award
    expect(competition).to have_attributes(route: "further_competition", further_competition_runner: "buyer")
    expect(competition).to be_ready_for_tender_pack

    dfe_support = first_run.find { |procurement| procurement.prototype_seed_key == "dfe-support-further-competition" }.award
    expect(dfe_support).to have_attributes(route: "further_competition", further_competition_runner: "dfe_support", completed_at: nil, current_step: "request_support")
  end
end
