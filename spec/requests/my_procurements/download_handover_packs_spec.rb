require "rails_helper"

RSpec.describe "Downloading contract handover packs", type: :request do
  let(:user) { create(:user) }
  let(:support_case) { create(:support_case) }
  let(:file) { fixture_file_upload(Rails.root.join("spec/fixtures/support/text-file.txt"), "text/plain") }

  before do
    Current.agent = create(:support_agent, :proc_ops)
    user_exists_in_dfe_sign_in(user:)
    user_is_signed_in(user:)
  end

  def upload_pack(kase)
    kase.document_uploader(files: [file]).save_contract_handover_pack!
    kase.upload_contract_handovers.sole
  end

  def download(pack)
    put my_procurements_download_handover_pack_path(support_case, document_type: pack.class, document_id: pack.id)
  end

  context "when the user is a recipient on the case" do
    before { create(:support_contract_recipient, support_case:, email: user.email) }

    it "serves a pack belonging to the case" do
      pack = upload_pack(support_case)
      download(pack)

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq(pack.file.download)
    end

    it "rejects a pack from another case before recording a download" do
      pack = upload_pack(create(:support_case))

      expect { download(pack) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(Support::DownloadContractHandover.exists?).to be(false)
    end
  end
end
