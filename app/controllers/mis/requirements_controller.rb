module Mis
  class RequirementsController < ApplicationController
    before_action :check_capability_one
    before_action :load_procurement, except: :suppliers
    before_action :load_step, only: %i[show update]

    STEP_ATTRIBUTES = {
      "pupil_numbers" => %i[pupil_count],
      "current_supplier" => %i[current_supplier],
      "contract_length" => %i[contract_years],
      "contract_extension" => %i[extend_contract],
      "extension_lengths" => %i[first_extension_years second_extension_years],
    }.freeze

    def resume
      return redirect_to mis_review_path(procurement) if procurement.resume_step == "review"

      redirect_to step_path(procurement.resume_step)
    end

    def show
      prepare_step
      render @step
    end

    def update
      prepare_step
      assign_step_attributes

      if procurement.valid?(@step.to_sym)
        procurement.complete_step!(@step)
        redirect_to after_step_path
      else
        render @step, status: :unprocessable_entity
      end
    end

    def suppliers
      query = params[:q].to_s.strip.downcase
      matches = Mis::Procurement::CURRENT_SUPPLIERS.select { |name| name.downcase.include?(query) }
      render json: matches.map { |name| { name: } }
    end

  private

    attr_reader :procurement

    def check_capability_one
      head :not_found if Rails.env.production? || !Flipper.enabled?(:mis_c1_procurement)
    end

    def load_procurement
      @procurement = current_user.mis_procurements.find(params[:id])
    end

    def load_step
      @step = Mis::Procurement.step_for(params[:step])
      raise ActionController::RoutingError, "Unknown step" unless @step
      return if procurement.step_reachable?(@step)

      redirect_to step_path(procurement.resume_step)
    end

    def prepare_step
      @from_check = params[:check] == "1"
      @return_step = return_step
      @back_path = back_path
      @schools = supported_schools if @step == "which_school"
    end

    def assign_step_attributes
      case @step
      when "which_school"
        procurement.support_organisation = supported_schools.find_by(id: step_params[:support_organisation_id])
      when "optional_features"
        assign_optional_features
      when "extra_support"
        procurement.selected_support_options = checked_values(:selected_support_options) & Mis::Procurement::SUPPORT_OPTIONS.keys
      when "contract_extension"
        procurement.assign_attributes(step_params.slice(:extend_contract))
        procurement.assign_attributes(first_extension_years: nil, second_extension_years: nil) unless procurement.extend_contract?
      when "extension_lengths"
        attributes = step_params.to_h
        attributes["second_extension_years"] = nil if attributes["second_extension_years"] == "none"
        procurement.assign_attributes(attributes)
      when *STEP_ATTRIBUTES.keys
        procurement.assign_attributes(step_params)
      end
    end

    def assign_optional_features
      procurement.no_optional_features = step_params[:no_optional_features] == "1"
      procurement.selected_modules = procurement.no_optional_features ? [] : checked_values(:selected_modules) & Mis::Procurement::MODULES
    end

    def step_params
      @step_params ||= params.fetch(:mis_procurement, {}).permit(
        :support_organisation_id,
        :no_optional_features,
        *STEP_ATTRIBUTES.values.flatten,
        selected_modules: [],
        selected_support_options: [],
      )
    end

    def checked_values(key)
      Array(step_params[key]).compact_blank
    end

    def after_step_path
      return step_path(return_step) if return_step

      return mis_review_path(procurement) if from_check? && procurement.requirements_complete?

      next_step = procurement.resume_step
      if next_step == "review"
        mis_review_path(procurement)
      else
        step_path(next_step, check: from_check? ? 1 : nil)
      end
    end

    def back_path
      return step_path(return_step) if return_step

      return mis_review_path(procurement) if from_check?

      previous = procurement.previous_step(@step)
      previous ? step_path(previous) : mis_before_you_start_path
    end

    def return_step
      Mis::Procurement.step_for(params[:return]) if params[:return].present?
    end

    def from_check?
      params[:check] == "1"
    end

    def step_path(step, **options)
      mis_requirement_step_path(procurement, step.dasherize, **options)
    end

    def supported_schools
      urns = UserPresenter.new(current_user).supported_schools.map(&:urn)
      Support::Organisation.active.where(urn: urns).order(:name)
    end
  end
end
