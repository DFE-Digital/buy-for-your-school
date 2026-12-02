require "rails_helper"

RSpec.describe Support::EstablishmentGroup, type: :model do
  subject(:establishment_group) { create(:support_establishment_group, establishment_group_type:) }

  let(:federation_type) { create(:support_establishment_group_type, code: 1) }
  let(:trust_type) { create(:support_establishment_group_type, code: 2) }

  let(:establishment_group_type) { federation_type }

  it { is_expected.to belong_to(:establishment_group_type) }

  describe "#organisations" do
    context "when the group is a federation" do
      let(:establishment_group_type) { federation_type }

      before do
        create(:support_organisation, name: "Fed School 1", federation_code: establishment_group.uid)
        create(:support_organisation, name: "Fed School 2", federation_code: establishment_group.uid)
        create(:support_organisation, name: "Fed School 3", federation_code: "1234")
      end

      it "returns associated organisations" do
        expect(establishment_group.organisations.pluck(:name)).to contain_exactly("Fed School 1", "Fed School 2")
      end
    end

    context "when the group is a trust" do
      let(:establishment_group_type) { trust_type }

      before do
        create(:support_organisation, name: "Trust School 1", trust_code: establishment_group.uid)
        create(:support_organisation, name: "Trust School 2", trust_code: establishment_group.uid)
        create(:support_organisation, name: "Trust School 3", trust_code: "1234")
      end

      it "returns associated organisations" do
        expect(establishment_group.organisations.pluck(:name)).to contain_exactly("Trust School 1", "Trust School 2")
      end
    end
  end

  describe ".find_sat_by_uid" do
    let(:sat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::SAT_CODE) }
    let(:mat_type) { create(:support_establishment_group_type, code: Support::EstablishmentGroupType::MAT_CODE) }

    it "returns the establishment group when it is a Single Academy Trust" do
      sat = create(:support_establishment_group, establishment_group_type: sat_type)

      expect(described_class.find_sat_by_uid(sat.uid)).to eq(sat)
    end

    it "returns nil when the establishment group is not a Single Academy Trust" do
      mat = create(:support_establishment_group, establishment_group_type: mat_type)

      expect(described_class.find_sat_by_uid(mat.uid)).to be_nil
    end

    it "returns nil when the uid is blank or unknown" do
      expect(described_class.find_sat_by_uid(nil)).to be_nil
      expect(described_class.find_sat_by_uid("unknown")).to be_nil
    end
  end
end
