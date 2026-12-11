module Support
  class DocumentDownloadsController < Cases::ApplicationController
    before_action :set_current_case, only: :update
    before_action :set_document, only: :show
    before_action :set_download_document, only: :update

    def show
      send_data @document.file.download, type: @document.file_type, disposition: "inline", filename: @document.file_name
    end

    def update
      send_data @download_document.file.download, type: @download_document.file_type, disposition: "attachment", filename: @download_document.file_name
    end

  private

    def set_current_case
      @current_case = Support::Case.find(params[:id])
    end

    def set_document
      case params[:type]
      when "EmailAttachment"
        @document = ::Email.find(params[:email_id]).attachments.find(params[:id])
      when "Support::CaseAttachment"
        @document = Support::Case.find(params[:case_id]).case_attachments.find(params[:id])
      when "Support::EmailTemplateAttachment"
        @document = Support::EmailTemplate.find(params[:template_id]).attachments.find(params[:id])
      else
        head :unsupported_media_type
      end
    end

    def set_download_document
      case params[:document_type]
      when "Support::CaseUploadDocument"
        @download_document = @current_case.upload_documents.find(params[:document_id])
      when "Support::EvaluatorsUploadDocument"
        @download_document = @current_case.evaluators_upload_documents.find(params[:document_id])
      when "Support::UploadContractHandover"
        @download_document = @current_case.upload_contract_handovers.find(params[:document_id])
      else
        head :unsupported_media_type
      end
    end
  end
end
