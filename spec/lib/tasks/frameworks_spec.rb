require "rails_helper"

RSpec.describe "Framework tasks" do
  let(:provider) { create(:frameworks_provider) }

  before do
    unless Rake::Task.task_defined?("frameworks:unarchive_future_expiry")
      Rake.application.rake_require("tasks/frameworks")
    end
    Rake::Task.define_task(:environment)
  end

  after do
    Rake::Task["frameworks:unarchive_future_expiry"].reenable
  end

  describe "frameworks:unarchive_future_expiry" do
    subject(:task) { Rake::Task["frameworks:unarchive_future_expiry"] }

    let!(:framework_to_restore) do
      create(
        :frameworks_framework,
        name: "Future-expiry framework",
        provider:,
        source: :faf_import,
        status: :archived,
        is_archived: true,
        faf_archived_at: Date.new(2026, 8, 17),
        provider_end_date: Date.new(2029, 12, 31),
      )
    end
    let!(:expired_framework) do
      create(
        :frameworks_framework,
        name: "Expired framework",
        provider:,
        source: :faf_import,
        status: :archived,
        is_archived: true,
        faf_archived_at: Date.new(2026, 8, 17),
        provider_end_date: Date.new(2026, 12, 2),
      )
    end
    let!(:manually_archived_framework) do
      create(
        :frameworks_framework,
        name: "Manually archived framework",
        provider:,
        source: :faf_import,
        status: :archived,
        is_archived: true,
        faf_archived_at: nil,
        provider_end_date: Date.new(2029, 12, 31),
      )
    end

    around do |example|
      travel_to(Date.new(2026, 12, 3)) { example.run }
    end

    it "previews matching frameworks without changing them by default" do
      expect { task.invoke }
        .to output(/Would restore 1 framework\(s\).*Future-expiry framework/m).to_stdout

      expect(framework_to_restore.reload).to have_attributes(
        status: "archived",
        is_archived: true,
        faf_archived_at: Date.new(2026, 8, 17),
      )
    end

    it "restores sync-archived frameworks with future expiry dates when applied" do
      expect { task.invoke("apply") }
        .to output(/Restoring 1 framework\(s\).*Future-expiry framework/m).to_stdout

      expect(framework_to_restore.reload).to have_attributes(
        status: "dfe_approved",
        is_archived: false,
        faf_archived_at: nil,
      )
      expect(expired_framework.reload.status).to eq("archived")
      expect(manually_archived_framework.reload.status).to eq("archived")
    end

    it "rejects unsupported actions" do
      expect { task.invoke("restore") }
        .to raise_error(ArgumentError, "Action must be 'apply' when provided")
    end
  end

  describe "frameworks:merge_duplicate_providers" do
    subject(:task) { Rake::Task["frameworks:merge_duplicate_providers"] }

    after do
      task.reenable
    end

    let!(:keeper) { create(:frameworks_provider, short_name: nil, name: "Laser Energy", created_at: 2.days.ago) }
    let!(:duplicate) { create(:frameworks_provider, short_name: nil, name: "laser energy", created_at: 1.day.ago) }
    let!(:framework) { create(:frameworks_framework, provider: duplicate) }

    it "previews duplicates without changing them by default" do
      expect { task.invoke }.not_to change(Frameworks::Provider, :count)
      expect(framework.reload.provider_id).to eq(duplicate.id)
    end

    it "moves frameworks to the oldest provider and deletes the duplicate when applied" do
      task.invoke("apply")

      expect(Frameworks::Provider.exists?(duplicate.id)).to be(false)
      expect(framework.reload.provider_id).to eq(keeper.id)
    end
  end
end
