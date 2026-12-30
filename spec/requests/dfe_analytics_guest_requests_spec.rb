RSpec.describe "Guest analytics requests", type: :request do
  let(:engagement_event) do
    { event: { type: "page_engagement", data: { page_path: "/procurement-support/sign_in", engaged_time_ms: 10_000 } } }
  end

  before do
    allow(DfE::Analytics::SendEvents).to receive(:do)
  end

  %w[TRUE FALSE].each do |enabled|
    context "when ENABLE_DFE_ANALYTICS is #{enabled}" do
      around do |example|
        ClimateControl.modify(ENABLE_DFE_ANALYTICS: enabled) { example.run }
      end

      it "handles a guest's background event without a sign-in redirect or authentication flash", :aggregate_failures do
        post dfe_analytics_events_path, params: engagement_event, as: :json

        expect(response).to have_http_status(:no_content)
        expect(response.headers["Location"]).to be_nil
        expect(request.flash[:notice]).to be_nil
      end

      it "does not display a sign-in warning on a subsequent public RFH page" do
        get sign_in_framework_requests_path
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(I18n.t("banner.session.visitor"))

        post dfe_analytics_events_path, params: engagement_event, as: :json

        # Directly navigate to the first page of RFH (Do you have a DfE Sign-in account?)
        get sign_in_framework_requests_path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(I18n.t("banner.session.visitor"))
      end
    end
  end
end
