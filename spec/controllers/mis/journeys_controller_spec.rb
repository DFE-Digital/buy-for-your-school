require "rails_helper"

RSpec.describe Mis::JourneysController do
  let(:user) { create(:user, :one_supported_school) }
  let(:procurement) { create(:mis_procurement) }

  before do
    Flipper.enable(:mis_c1_procurement)
    Flipper.enable(:mis_c2_award)
  end

  describe "GET #requirements" do
    it "does not allow another user to access a procurement" do
      user_is_signed_in(user:)

      expect { get :requirements, params: { id: procurement.id } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "GET #buying_route" do
    it "hides capability 2 when its feature flag is disabled" do
      Flipper.disable(:mis_c2_award)
      user_is_signed_in(user: procurement.user)
      procurement.update!(quoted_at: Time.current)

      get :buying_route, params: { id: procurement.id }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET #start" do
    it "does not expose synthetic demo quotes in production" do
      allow(Rails.env).to receive(:production?).and_return(true)

      get :start

      expect(response).to have_http_status(:not_found)
    end
  end
end
