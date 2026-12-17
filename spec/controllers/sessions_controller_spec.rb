require "rails_helper"

describe SessionsController do
  let(:session) { {} }
  let(:user)    { build(:user) }

  around do |example|
    ClimateControl.modify(PROC_OPS_TEAM: "DSI Caseworkers") do
      example.run
    end
  end

  describe "post-login redirection" do
    before do
      auth = { "uid" => 123 }
      controller.request.env["omniauth.auth"] = auth
      allow(CreateUser).to receive(:new).with(auth:).and_return(-> { user })
      get :create, session:
    end

    context "when the user is internal" do
      let(:user) { create(:user, :caseworker) }

      it "redirects to the cms_entrypoint_path" do
        expect(response).to redirect_to(cms_entrypoint_path)
      end
    end

    context "when user logging in from RFH flow" do
      let(:session) { { faf_referrer: "/" } }

      it "redirects to confirm_sign_in_framework_requests_path" do
        expect(response).to redirect_to(confirm_sign_in_framework_requests_path)
      end

      context "when the user is internal" do
        let(:user) { create(:user, :caseworker) }

        it "redirects to confirm_sign_in_framework_requests_path" do
          expect(response).to redirect_to(confirm_sign_in_framework_requests_path)
        end
      end
    end

    context "when user is invalid" do
      let(:user) { :invalid }

      it "redirects to root_path" do
        expect(response).to redirect_to(root_path)
      end
    end

    context "when user has no organisations" do
      let(:user) { :no_organisation }

      it "renders sessions/no_organisation_error" do
        expect(response).to render_template("sessions/no_organisation_error")
      end
    end

    context "when user has organisations but none are supported" do
      let(:user) { :unsupported }

      it "renders sessions/unsupported_organisation_error" do
        expect(response).to render_template("sessions/unsupported_organisation_error")
      end
    end

    context "when user logging in from unique_link evaluation journey" do
      let(:support_case) { create(:support_case) }
      let(:session) { { email_evaluator_link: evaluation_verify_evaluators_unique_link_path(support_case) } }

      before do
        session.delete(:email_school_buyer_link)
        session.delete(:school_buyer_signin_link)
      end

      it "redirects to evaluation_verify_evaluators_unique_link_path" do
        expect(response).to redirect_to(evaluation_verify_evaluators_unique_link_path(support_case))
      end
    end

    context "when user logging in from unique_link contract handover journey" do
      let(:support_case) { create(:support_case) }
      let(:session) { { email_school_buyer_link: my_procurements_task_path(support_case) } }

      before do
        session.delete(:email_evaluator_link)
        session.delete(:evaluator_signin_link)
      end

      it "redirects to my_procurements_verify_unique_link_path" do
        expect(response).to redirect_to(my_procurements_task_path(support_case))
      end
    end

    context "when user logging in from energy form started link" do
      let(:support_case) { create(:support_case) }
      let(:onboarding_case) { create(:onboarding_case, support_case:) }
      let(:energy_task_list_path) { energy_case_tasks_path(case_id: onboarding_case.id) }

      let(:session) do
        {
          energy_case_tasks_path: energy_task_list_path,
          energy_onboarding: true,
        }
      end

      it "redirects to task list" do
        expect(response).to redirect_to(energy_task_list_path)
      end
    end
  end

  describe "#failure and flash messages" do
    it "sets the failure flash message" do
      get(:failure, session:)

      expect(flash[:notice]).to eq(I18n.t("banner.session.failure"))
    end

    it "redirects to cms_signin_path when no other links are available on the session" do
      expect(get(:failure, session:)).to redirect_to(cms_signin_path)
    end

    it "redirects to energy_start_path when energy_onboarding flag is present" do
      session[:energy_onboarding] = true

      expect(get(:failure, session:)).to redirect_to(energy_start_path)
    end

    it "redirects to evaluator_signin_link when evaluator_signin_link is present" do
      evaluation_signin_path = evaluation_signin_path(id: "123")
      session[:evaluator_signin_link] = evaluation_signin_path

      expect(get(:failure, session:)).to redirect_to(evaluation_signin_path)
    end
  end
end
