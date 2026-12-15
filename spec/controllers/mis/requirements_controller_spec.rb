require "rails_helper"

RSpec.describe Mis::RequirementsController do
  let(:user) { create(:user, :one_supported_school) }
  let(:procurement) { create(:mis_procurement, user:, completed_steps: %w[which_school], current_step: "pupil_numbers") }

  before do
    Flipper.enable(:mis_c1_procurement)
    user_is_signed_in(user:)
  end

  it "does not allow another user to access a procurement" do
    other = create(:mis_procurement)

    expect { get :show, params: { id: other.id, step: "which-school" } }
      .to raise_error(ActiveRecord::RecordNotFound)
  end

  it "resumes at the first unanswered step" do
    get :resume, params: { id: procurement.id }

    expect(response).to redirect_to(mis_requirement_step_path(procurement, "pupil-numbers"))
  end

  it "does not allow skipping ahead of the current step" do
    get :show, params: { id: procurement.id, step: "contract-length" }

    expect(response).to redirect_to(mis_requirement_step_path(procurement, "pupil-numbers"))
  end

  it "saves a step's answers to the draft without completing later steps" do
    patch :update, params: { id: procurement.id, step: "pupil-numbers", mis_procurement: { pupil_count: "450" } }

    expect(procurement.reload).to have_attributes(pupil_count: 450, current_step: "confirm_pupil_numbers")
    expect(procurement.completed_steps).to eq(%w[which_school pupil_numbers])
  end

  it "returns to the confirm page after changing pupil numbers from it" do
    patch :update, params: { id: procurement.id, step: "pupil-numbers", return: "confirm-pupil-numbers", mis_procurement: { pupil_count: "450" } }

    expect(response).to redirect_to(mis_requirement_step_path(procurement, "confirm-pupil-numbers"))
  end

  it "does not advance when the answer is invalid" do
    patch :update, params: { id: procurement.id, step: "pupil-numbers", mis_procurement: { pupil_count: "abc" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(procurement.reload.completed_steps).to eq(%w[which_school])
  end
end
