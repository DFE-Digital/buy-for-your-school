RSpec.describe CmsPortalPolicy do
  subject(:policy) { described_class.new(agent, nil) }

  let(:agent) { build(:support_agent, roles:) }

  context "when the agent is a Digital Team Staff Member (internal)" do
    let(:roles) { %w[internal] }

    it "can view case data but cannot modify case records" do
      expect(policy.access_proc_ops_portal?).to be true
      expect(policy.modify_case_records?).to be false
    end

    it "can manage agents and grant any role, including global admin" do
      expect(policy.manage_agents?).to be true
      expect(policy.grantable_role_names).to include("global_admin", "internal", "procops")
    end
  end

  context "when the agent is proc-ops staff" do
    let(:roles) { %w[procops] }

    it "can modify case records" do
      expect(policy.modify_case_records?).to be true
    end
  end
end
