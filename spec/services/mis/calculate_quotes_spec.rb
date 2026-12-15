require "rails_helper"

RSpec.describe Mis::CalculateQuotes do
  let(:school) { create(:support_organisation) }
  let(:procurement) do
    create(
      :mis_procurement,
      support_organisation: school,
      pupil_count: 300,
      contract_years: 2,
      selected_modules: %w[Finance],
      selected_support_options: %w[Helpline],
    )
  end

  it "stores clearly marked synthetic quote rows and replaces them on recalculation" do
    first_run = described_class.new(procurement).call
    second_run = described_class.new(procurement).call

    expect(first_run.size).to eq(3)
    expect(first_run).to all(have_attributes(demo_only: true))
    expect(first_run.map(&:total)).to all(be > 0)
    expect(first_run.map(&:id)).not_to eq(second_run.map(&:id))
    expect(procurement.reload.quotes.count).to eq(3)
    expect(procurement.quoted_at).to be_present
  end

  it "does not calculate quotes before a school is selected" do
    procurement.update_column(:support_organisation_id, nil)

    expect { described_class.new(procurement).call }
      .to raise_error(ArgumentError, "Procurement must have a school before quotes are calculated")
  end

  it "does not replace quotes after an award has started" do
    procurement.create_award!(route: :direct_award)

    expect { described_class.new(procurement).call }
      .to raise_error(ArgumentError, "Quotes cannot be recalculated after an award is started")
  end
end
