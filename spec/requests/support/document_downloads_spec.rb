require "rails_helper"

describe "Document downloads" do
  let!(:email_attachment) { create(:support_email_attachment) }

  describe "Downloading a case upload" do
    let(:support_case) { create(:support_case) }
    let(:other_case) { create(:support_case) }
    let(:file) { fixture_file_upload(Rails.root.join("spec/fixtures/support/text-file.txt"), "text/plain") }

    before do
      agent_is_signed_in
      Current.agent = create(:support_agent, :proc_ops)
    end

    [
      [:save!, :upload_documents],
      [:save_evaluation_document!, :evaluators_upload_documents],
      [:save_contract_handover_pack!, :upload_contract_handovers],
    ].each do |save_method, association|
      context "for #{association}" do
        let(:document) do
          uploader = support_case.document_uploader(files: [file])
          if save_method == :save_evaluation_document!
            uploader.save_evaluation_document!(create(:support_evaluator, support_case:), false)
          else
            uploader.public_send(save_method)
          end
          support_case.public_send(association).sole
        end

        it "downloads a document from the requested case" do
          put support_document_download_path(support_case, document_type: document.class, document_id: document.id)

          expect(response).to have_http_status(:ok)
          expect(response.body).to eq(document.file.download)
        end

        it "rejects a document from another case" do
          expect do
            put support_document_download_path(other_case, document_type: document.class, document_id: document.id)
          end.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end
  end

  describe "Accessing an email attachment" do
    context "when agent is not logged in" do
      it "redirects to the CMS login page" do
        get support_document_download_path(email_attachment, type: "Support::EmailAttachment")
        expect(response).to redirect_to("/cms/sign-in")
      end
    end
  end

  describe "Accessing an invalid document type" do
    context "when agent is logged in" do
      before { agent_is_signed_in }

      it "renders 415" do
        get support_document_download_path(email_attachment, type: "SomethingRandom")
        expect(response.status).to eq(415)
      end
    end
  end
end
