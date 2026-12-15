require "wicked_pdf"

module Mis
  class AwardsController < ApplicationController
    include HasDateParams

    before_action :check_capability_two
    before_action :load_procurement
    before_action :require_quotes
    before_action :load_award
    before_action :load_step, only: %i[show update]
    before_action :require_completed_award, only: %i[contract_documents sign_contract download_contract]
    before_action :require_completed_competition, only: %i[tender_pack download_tender_pack]
    before_action :require_simulated_support_request, only: :support_confirmation

    STEP_ATTRIBUTES = {
      "buying_route" => %i[route],
      "supplier" => %i[quote_id],
      "supplier_availability" => %i[supplier_can_meet_dates],
      "implementation_contact" => %i[implementation_contact_name implementation_contact_email],
      "current_contract" => %i[current_contract_value current_contract_years],
      "further_competition" => %i[further_competition_runner],
      "request_support" => [],
    }.freeze

    def resume
      redirect_to destination_path
    end

    def show
      prepare_step
      render @step
    end

    def update
      prepare_step
      return redirect_to destination_path if @step == "request_support" && @award.support_request_simulated?

      assign_step_attributes
      @award.completed_at = nil
      if @award.valid?(@step.to_sym)
        @award.complete_step!(@step)
        if @step == "supplier_availability" && !@award.supplier_can_meet_dates_yes?
          redirect_to destination_path, alert: "Your preferred supplier must confirm they can meet your implementation dates before you can continue."
        else
          redirect_to destination_path
        end
      else
        render @step, status: :unprocessable_entity
      end
    end

    def contract_documents; end

    def sign_contract; end

    def tender_pack; end

    def support_confirmation; end

    def download_contract
      download_sample("contract")
    end

    def download_tender_pack
      download_sample("tender_pack")
    end

  private

    def check_capability_two
      head :not_found if Rails.env.production? || !Flipper.enabled?(:mis_c2_award)
    end

    def load_procurement
      @procurement = current_user.mis_procurements.find(params[:id])
    end

    def require_quotes
      redirect_to mis_review_path(@procurement) unless @procurement.quoted_at? && @procurement.quotes.exists?
    end

    def load_award
      @award = @procurement.award || @procurement.build_award
    end

    def load_step
      @step = Mis::Award.step_for(params[:step])
      raise ActionController::RoutingError, "Unknown step" unless @step

      redirect_to destination_path unless @award.step_reachable?(@step)
    end

    def prepare_step
      previous = @award.previous_step(@step)
      @back_path = previous ? step_path(previous) : mis_quotes_path(@procurement)
      @quotes = @procurement.quotes.order(:supplier) if @step == "supplier"
    end

    def assign_step_attributes
      attributes = params.fetch(:mis_award, ActionController::Parameters.new).permit(*STEP_ATTRIBUTES.fetch(@step))
      @award.assign_attributes(attributes)
      @award.reset_route_progress if @step == "buying_route" && @award.route_changed?
      @award.reset_supplier_availability if @step == "supplier" && @award.quote_id_changed?
      if @step == "further_competition" && @award.further_competition_runner_changed?
        @award.completed_steps -= %w[request_support]
      end
      if @step == "supplier_availability"
        @award.contract_start_on = contract_start_on
      end
      if @step == "current_contract"
        @award.current_contract_value = nil if attributes[:current_contract_value].blank?
        @award.current_contract_years = nil if attributes[:current_contract_years].blank?
      end
    end

    def contract_start_on
      parts = date_param(:mis_award, :contract_start_on_input)
      return if parts.values.all?(&:blank?)

      year = Integer(parts.fetch(:year), 10)
      raise Date::Error if year <= 0

      Date.new(year, Integer(parts.fetch(:month)), Integer(parts.fetch(:day), 10))
    rescue ArgumentError, TypeError
      preserve_date_param(@award, :mis_award, :contract_start_on_input)
      nil
    end

    def destination_path
      case @award.resume_step
      when "contract_documents"
        mis_contract_documents_path(@procurement)
      when "tender_pack"
        mis_tender_pack_path(@procurement)
      when "support_confirmation"
        mis_support_confirmation_path(@procurement)
      else
        step_path(@award.resume_step)
      end
    end

    def step_path(step)
      mis_award_step_path(@procurement, step.dasherize)
    end

    def require_completed_award
      redirect_to destination_path unless @award.ready_for_documents?
    end

    def require_completed_competition
      redirect_to destination_path unless @award.ready_for_tender_pack?
    end

    def require_simulated_support_request
      redirect_to destination_path unless @award.support_request_simulated?
    end

    def download_sample(kind)
      @document_kind = kind
      html = render_to_string(template: "mis/awards/sample_pdf", layout: "pdf", formats: [:html])
      data = WickedPdf.new.pdf_from_string(html, encoding: "UTF-8", page_size: "A4")
      send_data data, filename: "mis-sample-#{kind.dasherize}.pdf", type: "application/pdf", disposition: "attachment"
    end
  end
end
