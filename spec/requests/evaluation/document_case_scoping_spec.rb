require "rails_helper"

RSpec.describe "Evaluation document case scoping", type: :request do
  let(:user) { create(:user) }
  let(:current_case) { create(:support_case) }
  let(:other_case) { create(:support_case) }
  let(:file) { fixture_file_upload(Rails.root.join("spec/fixtures/support/text-file.txt"), "text/plain") }

  before do
    Current.agent = create(:support_agent, :proc_ops)
    create(:support_evaluator, support_case: current_case, email: user.email, dsi_uid: user.dfe_sign_in_uid)
    Current.user = user
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)
  end

  it "does not download a document belonging to another case" do
    other_case.document_uploader(files: [file]).save!
    foreign_document = other_case.upload_documents.last

    expect do
      put evaluation_download_document_path(current_case, document_type: foreign_document.class, document_id: foreign_document.id)
    end.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "downloads an evaluation upload from the current case" do
    current_case.document_uploader(files: [file]).save_evaluation_document!(Support::Evaluator.find_by!(support_case: current_case), false)
    uploaded_document = current_case.evaluators_upload_documents.last

    put evaluation_download_document_path(current_case, document_type: uploaded_document.class, document_id: uploaded_document.id)

    expect(response).to have_http_status(:ok)
    expect(response.headers["Content-Type"]).to eq("text/plain")
  end

  it "rejects an unsupported document type" do
    current_case.document_uploader(files: [file]).save!
    document = current_case.upload_documents.last

    put evaluation_download_document_path(current_case, document_type: "Support::Document", document_id: document.id)

    expect(response).to have_http_status(:unsupported_media_type)
  end

  it "does not delete an uploaded document belonging to another case" do
    other_case.document_uploader(files: [file]).save_evaluation_document!(user, false)
    foreign_document = other_case.evaluators_upload_documents.last

    expect do
      delete evaluation_upload_completed_document_path(case_id: current_case.id,
                                                        confirm: true,
                                                        document_id: foreign_document.id)
    end.to raise_error(ActiveRecord::RecordNotFound)

    expect(foreign_document.reload).to be_persisted
    expect(Support::Document.exists?(foreign_document.attachable_id)).to be true
  end
end
