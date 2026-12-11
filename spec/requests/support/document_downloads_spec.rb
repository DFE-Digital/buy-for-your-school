require "rails_helper"

describe "Document downloads" do
  let!(:email_attachment) { create(:support_email_attachment) }

  describe "Viewing an attachment through its parent" do
    before { agent_is_signed_in }

    [
      %i[email_attachment email_id support_email email],
      %i[support_case_attachment case_id support_case case],
      %i[support_email_template_attachment template_id support_email_template template],
    ].each do |attachment_factory, parent_param, parent_factory, association|
      context "with #{attachment_factory}" do
        let(:attachment) { create(attachment_factory) }
        let(:parent) { attachment.public_send(association) }
        let(:download_type) { attachment.class.name }
        let(:other_parent) { create(parent_factory) }

        it "serves an attachment belonging to the requested parent" do
          get support_document_download_path(attachment, type: download_type, parent_param => parent.id)

          expect(response).to have_http_status(:ok)
          expect(response.body).to eq(attachment.file.download)
        end

        it "rejects an attachment belonging to another parent" do
          expect {
            get support_document_download_path(attachment, type: download_type, parent_param => other_parent.id)
          }.to raise_error(ActiveRecord::RecordNotFound)
        end

        it "requires a parent ID" do
          expect {
            get support_document_download_path(attachment, type: download_type)
          }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end

    it "serves attachments on framework evaluation emails" do
      email = create(:email, ticket: create(:frameworks_evaluation))
      attachment = create(:email_attachment, email:)

      get support_document_download_path(attachment, type: attachment.class, email_id: email.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq(attachment.file.download)
    end
  end

  describe "Downloading a case upload" do
    let(:support_case) { create(:support_case) }
    let(:other_case) { create(:support_case) }
    let(:file) { fixture_file_upload(Rails.root.join("spec/fixtures/support/text-file.txt"), "text/plain") }

    before do
      agent_is_signed_in
      Current.agent = create(:support_agent, :proc_ops)
    end

    [
      %i[save! upload_documents],
      %i[save_evaluation_document! evaluators_upload_documents],
      %i[save_contract_handover_pack! upload_contract_handovers],
    ].each do |save_method, association|
      context "with #{association}" do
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
          expect {
            put support_document_download_path(other_case, document_type: document.class, document_id: document.id)
          }.to raise_error(ActiveRecord::RecordNotFound)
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
