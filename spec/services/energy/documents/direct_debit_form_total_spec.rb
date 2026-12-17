require "rails_helper"

RSpec.describe Energy::Documents::DirectDebitFormTotal, type: :model do
  subject(:service) { described_class.new(onboarding_case:, current_user: user, flatten:) }

  let(:support_organisation) { create(:support_organisation, name: "Bede Academy", telephone_number: "9876543210") }
  let(:user) { create(:user, :many_supported_schools_and_groups) }
  let(:support_case) { create(:support_case, organisation: support_organisation) }
  let(:onboarding_case) { create(:onboarding_case, support_case:) }
  let(:flatten) { false }
  let(:onboarding_case_organisation) { create(:energy_onboarding_case_organisation, :with_billing_address, onboarding_case:, onboardable: support_organisation) }
  let!(:gas_meter) { create(:energy_gas_meter, :with_valid_data, mprn: "121212", onboarding_case_organisation:) }

  let(:pdftk) { SpecSupport::FakePdfForms.new }
  let(:fields) { pdftk.get_fields(service.output_pdf_file) }
  let(:values) { fields.map(&:value).compact }
  let(:county) { "Wessex" }

  def field_value(name)
    fields.find { |field| field.name == name }&.value
  end

  describe "#call" do
    before { allow(PdfForms).to receive(:new).and_return(pdftk) }

    context "with a single meter" do
      before { service.call }

      it "passes the expected output values to the PDF form writer" do
        expect(pdftk.outputs).to have_key(service.output_pdf_file.to_s)

        # Service User Number Default to: 856723 Always populate
        # Freepost address Default to: Major Business Credit TotalEnergies Gas & Power Bridge Gate, 55-57 High Street, Redhill, Surrey RH1 1RX Always populate

        # Direct debit payments to match our invoices: Company Name Site/Trust Name selected from online form where user selects the address of the payment School/Trust name - always populate with which one is selected
        expect(values).to include(support_organisation.name)

        # Direct debit payments to match our invoices: Address Address of the Site/Trust selected from above School/Trust Address - always populate with which one is selected
        expect(field_value("Address-1")).to eq("Foot St")
        expect(field_value("Address-2")).to eq("Marsh House")
        expect(field_value("Address-3")).to eq("Anytown, #{county}")

        # Direct debit payments to match our invoices: Postcode Postcode of the Site/Trust selected from above School/Trust postcode - always populate with which one is selected
        expect(fields.find { |f| f.name == "Post Code 1" }.value).to eq("NE32 2TY")

        # MPRN (Single) MPRN value from online form Always populate
        expect(fields.find { |f| f.name == "MPR" }.value).to eq gas_meter.mprn

        # All other fields leave blank Leave blank School to populate
      end
    end

    context "with multiple meters" do
      let!(:gas_meter_2) { create(:energy_gas_meter, :with_valid_data, mprn: "242424", onboarding_case_organisation:) }
      let!(:gas_meter_3) { create(:energy_gas_meter, :with_valid_data, mprn: "353535", onboarding_case_organisation:) }

      before { service.call }

      it "fills in details as expected" do
        aggregate_failures "address details" do
          expect(field_value("Address-1")).to eq("Foot St")
          expect(field_value("Address-2")).to eq("Marsh House")
          expect(field_value("Address-3")).to eq("Anytown, #{county}")
          expect(field_value("Post Code 1")).to eq("NE32 2TY")
        end

        aggregate_failures "single meter number" do
          expect(fields.find { |f| f.name == "MPR" }.value).to eq ""
        end

        aggregate_failures "additional meter numbers" do
          # Multiple MPRN list MPRN count > 1 Include Second page of this PDF with box layout with multiple MPRN With title ‘Multiple MPRN listed below’
          expect(field_value("m1-1")).to eq gas_meter.mprn.split("").first
          expect(field_value("m1-6")).to eq gas_meter.mprn.split("").last
          expect(field_value("m2-1")).to eq gas_meter_2.mprn.split("").first
          expect(field_value("m2-6")).to eq gas_meter_2.mprn.split("").last
          expect(field_value("m3-1")).to eq gas_meter_3.mprn.split("").first
          expect(field_value("m3-6")).to eq gas_meter_3.mprn.split("").last
        end
      end

      it "injects each sorted MPRN into the multi-meter digit boxes" do
        expect(service.input_pdf_template_file.basename.to_s).to eq("direct_debit_total_multi_mprn_number.pdf")

        mprns = [gas_meter, gas_meter_2, gas_meter_3].map(&:mprn).sort
        mprns.each_with_index do |mprn, row|
          mprn.chars.each_with_index do |digit, col|
            expect(field_value("m#{row + 1}-#{col + 1}")).to eq(digit)
          end

          ((mprn.length + 1)..13).each do |col|
            expect(field_value("m#{row + 1}-#{col}")).to be_blank
          end
        end

        ((mprns.length + 1)..Energy::GasMeter::MAX_METER_COUNT).each do |row|
          (1..13).each do |col|
            expect(field_value("m#{row}-#{col}")).to be_blank
          end
        end
      end
    end
  end
end
