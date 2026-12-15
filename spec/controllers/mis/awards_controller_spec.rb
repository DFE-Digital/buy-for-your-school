require "rails_helper"

RSpec.describe Mis::AwardsController do
  render_views

  let(:procurement) { create(:mis_procurement) }
  let(:award) { procurement.create_award!(route: :direct_award, completed_steps: %w[buying_route], current_step: "supplier") }
  let(:quote) { procurement.quotes.order(:total).first }

  before do
    Flipper.enable(:mis_c2_award)
    user_is_signed_in(user: procurement.user)
    Mis::CalculateQuotes.new(procurement).call
  end

  it "hides capability two when disabled" do
    Flipper.disable(:mis_c2_award)

    get :show, params: { id: procurement.id, step: "buying-route" }

    expect(response).to have_http_status(:not_found)
  end

  it "hides capability two in production" do
    allow(Rails.env).to receive(:production?).and_return(true)

    get :show, params: { id: procurement.id, step: "buying-route" }

    expect(response).to have_http_status(:not_found)
  end

  it "requires stored quotes before starting an award" do
    procurement.update!(quoted_at: nil)

    get :resume, params: { id: procurement.id }

    expect(response).to redirect_to(mis_review_path(procurement))
  end

  it "does not allow accessing another user's procurement" do
    other = create(:mis_procurement)

    expect { get :resume, params: { id: other.id } }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "saves the chosen route and resumes at its first unanswered step" do
    patch :update, params: { id: procurement.id, step: "buying-route", mis_award: { route: "direct_award" } }

    expect(procurement.reload.award).to have_attributes(route: "direct_award", current_step: "supplier", completed_steps: %w[buying_route], completed_at: nil)
    get :resume, params: { id: procurement.id }
    expect(response).to redirect_to(mis_award_step_path(procurement, "supplier"))
  end

  it "renders a validation error for an invalid route without creating an award" do
    patch :update, params: { id: procurement.id, step: "buying-route", mis_award: { route: "unknown" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Select how you would like to buy your MIS")
    expect(procurement.reload.award).to be_nil
  end

  it "guards direct links to later steps and document downloads" do
    award
    get :show, params: { id: procurement.id, step: "implementation-contact" }
    expect(response).to redirect_to(mis_award_step_path(procurement, "supplier"))

    get :download_contract, params: { id: procurement.id }
    expect(response).to redirect_to(mis_award_step_path(procurement, "supplier"))
  end

  it "rejects a supplier quote from another procurement" do
    award
    other = create(:mis_procurement)
    foreign_quote = Mis::CalculateQuotes.new(other).call.first

    patch :update, params: { id: procurement.id, step: "supplier", mis_award: { quote_id: foreign_quote.id } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(award.reload.quote_id).to be_nil
  end

  it "saves supplier selection without accepting fields from later steps" do
    award
    patch :update, params: { id: procurement.id, step: "supplier", mis_award: { quote_id: quote.id, implementation_contact_email: "ignored@example.test" } }

    expect(award.reload).to have_attributes(quote_id: quote.id, implementation_contact_email: nil, current_step: "supplier_availability", completed_at: nil)
  end

  it "preserves and reports an invalid date without advancing" do
    award.update!(quote:, completed_steps: %w[buying_route supplier], current_step: "supplier_availability")

    patch :update, params: {
      id: procurement.id,
      step: "supplier-availability",
      mis_award: { "contract_start_on_input(1i)" => "2027", "contract_start_on_input(2i)" => "2", "contract_start_on_input(3i)" => "31", supplier_can_meet_dates: "yes" },
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Enter a valid contract start date")
    expect(Nokogiri::HTML(response.body).at_css('input[name="mis_award[contract_start_on_input(3i)]"]')["value"]).to eq("31")
    expect(award.reload.completed_steps).to eq(%w[buying_route supplier])
    expect(award.contract_start_on).to be_nil
  end

  it "persists unconfirmed availability but prevents progression to contract generation" do
    award.update!(quote:, completed_steps: %w[buying_route supplier], current_step: "supplier_availability")

    patch :update, params: {
      id: procurement.id,
      step: "supplier-availability",
      mis_award: { "contract_start_on_input(1i)" => "2027", "contract_start_on_input(2i)" => "9", "contract_start_on_input(3i)" => "1", supplier_can_meet_dates: "not_discussed" },
    }

    expect(award.reload).to have_attributes(supplier_can_meet_dates: "not_discussed", contract_start_on: Date.new(2027, 9, 1), current_step: "supplier_availability", completed_at: nil)
    expect(response).to redirect_to(mis_award_step_path(procurement, "supplier-availability"))
    expect(flash[:alert]).to be_present
  end

  it "requires a valid implementation contact before progressing" do
    complete_availability

    patch :update, params: { id: procurement.id, step: "implementation-contact", mis_award: { implementation_contact_name: "", implementation_contact_email: "invalid" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Enter the contact name", "Enter an email address in the correct format")
    expect(award.reload.current_step).to eq("implementation_contact")
  end

  it "accepts unknown current-contract values and completes the direct award" do
    complete_contact

    patch :update, params: { id: procurement.id, step: "current-contract", mis_award: { current_contract_value: "", current_contract_years: "" } }

    expect(award.reload).to have_attributes(current_contract_value: nil, current_contract_years: nil, current_step: "contract_documents", completed_at: be_present)
    expect(response).to redirect_to(mis_contract_documents_path(procurement))
  end

  it "rejects invalid current-contract values" do
    complete_contact

    patch :update, params: { id: procurement.id, step: "current-contract", mis_award: { current_contract_value: "-1", current_contract_years: "1.5" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(award.reload.completed_at).to be_nil
  end

  it "invalidates availability when changing the selected supplier" do
    complete_contact
    award.complete_step!("current_contract")
    replacement = procurement.quotes.where.not(id: quote.id).first

    patch :update, params: { id: procurement.id, step: "supplier", mis_award: { quote_id: replacement.id } }

    expect(award.reload).to have_attributes(quote_id: replacement.id, contract_start_on: nil, supplier_can_meet_dates: nil, completed_at: nil, current_step: "supplier_availability")
    expect(response).to redirect_to(mis_award_step_path(procurement, "supplier-availability"))
  end

  it "clears incompatible answers when switching routes" do
    complete_contact
    award.complete_step!("current_contract")

    patch :update, params: { id: procurement.id, step: "buying-route", mis_award: { route: "further_competition" } }

    expect(award.reload).to have_attributes(route: "further_competition", quote_id: nil, contract_start_on: nil, implementation_contact_email: nil, completed_at: nil, completed_steps: %w[buying_route])
    expect(response).to redirect_to(mis_award_step_path(procurement, "further-competition"))
  end

  it "downloads an explicitly labelled sample contract PDF after completion" do
    complete_contact
    award.complete_step!("current_contract")

    get :download_contract, params: { id: procurement.id }

    expect(response.media_type).to eq("application/pdf")
    expect(response.headers["Content-Disposition"]).to include("mis-sample-contract.pdf")
    expect(response.body).to start_with("%PDF-")
  end

  it "downloads an explicitly labelled sample tender pack after buyer-run selection" do
    award.update!(route: :further_competition, further_competition_runner: :buyer, completed_steps: Mis::Award::COMPETITION_STEPS, current_step: "tender_pack", completed_at: Time.current)

    get :download_tender_pack, params: { id: procurement.id }

    expect(response.media_type).to eq("application/pdf")
    expect(response.headers["Content-Disposition"]).to include("mis-sample-tender-pack.pdf")
    expect(response.body).to start_with("%PDF-")
  end

  it "does not show a support confirmation before the request step is submitted" do
    award.update!(route: :further_competition, further_competition_runner: :dfe_support, completed_steps: Mis::Award::COMPETITION_STEPS, current_step: "request_support")

    get :support_confirmation, params: { id: procurement.id }

    expect(response).to redirect_to(mis_award_step_path(procurement, "request-support"))
  end

  it "persists a simulated support request and handles repeated submissions without creating a case" do
    award.update!(route: :further_competition, further_competition_runner: :dfe_support, completed_steps: Mis::Award::COMPETITION_STEPS, current_step: "request_support")

    expect {
      patch :update, params: { id: procurement.id, step: "request-support" }
    }.not_to change(Support::Case, :count)

    expect(response).to redirect_to(mis_support_confirmation_path(procurement))
    expect(award.reload).to have_attributes(current_step: "support_confirmation", completed_at: be_present)
    expect(award.completed_steps).to include("request_support")
    submitted_at = award.completed_at

    patch :update, params: { id: procurement.id, step: "request-support" }

    expect(response).to redirect_to(mis_support_confirmation_path(procurement))
    expect(award.reload.completed_at).to eq(submitted_at)
    expect(award).not_to be_ready_for_tender_pack
  end

  it "requires a new simulated submission after switching away from and back to DfE support" do
    award.update!(route: :further_competition, further_competition_runner: :dfe_support, completed_steps: Mis::Award::COMPETITION_STEPS, current_step: "request_support")
    award.complete_step!("request_support")

    patch :update, params: { id: procurement.id, step: "further-competition", mis_award: { further_competition_runner: "buyer" } }

    expect(award.reload.completed_steps).not_to include("request_support")
    expect(award).to be_ready_for_tender_pack

    patch :update, params: { id: procurement.id, step: "further-competition", mis_award: { further_competition_runner: "dfe_support" } }

    expect(award.reload).to have_attributes(current_step: "request_support", completed_at: nil)
    expect(response).to redirect_to(mis_award_step_path(procurement, "request-support"))
  end

private

  def complete_availability
    award.update!(quote:, contract_start_on: Date.new(2027, 9, 1), supplier_can_meet_dates: :yes, completed_steps: %w[buying_route supplier supplier_availability], current_step: "implementation_contact")
  end

  def complete_contact
    complete_availability
    award.update!(implementation_contact_name: "Alex Example", implementation_contact_email: "alex@example.test", completed_steps: %w[buying_route supplier supplier_availability implementation_contact], current_step: "current_contract")
  end
end
