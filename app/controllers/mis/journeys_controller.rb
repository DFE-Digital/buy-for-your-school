module Mis
  class JourneysController < ApplicationController
    include HasDateParams

    skip_before_action :authenticate_user!, only: %i[start before_you_start]
    before_action :check_capability_one, only: %i[
      start
      start_procurement
      before_you_start
      create_procurement
      requirements
      update_requirements
      review
      calculate_quotes
      quotes
    ]
    before_action :check_capability_two, only: %i[
      buying_route
      update_buying_route
      award_details
      update_award_details
      further_competition
      update_further_competition
      tender_pack
      contract_documents
      sign_contract
    ]
    before_action :load_procurement, only: %i[
      requirements
      update_requirements
      review
      calculate_quotes
      quotes
      buying_route
      update_buying_route
      award_details
      update_award_details
      further_competition
      update_further_competition
      tender_pack
      contract_documents
      sign_contract
    ]
    before_action :require_quotes, only: %i[buying_route update_buying_route award_details update_award_details further_competition update_further_competition tender_pack contract_documents sign_contract]

    def start
      remember_mis_referrer
    end

    def start_procurement
      redirect_to mis_before_you_start_path
    end

    def before_you_start
      remember_mis_referrer
    end

    def create_procurement
      @procurement = current_user.mis_procurements.create!
      redirect_to mis_requirements_path(@procurement)
    end

    def requirements
      @schools = supported_schools
    end

    def update_requirements
      @schools = supported_schools
      attributes = procurement_params
      school_id = attributes.delete(:support_organisation_id)
      procurement.assign_attributes(attributes)
      procurement.support_organisation = @schools.find { |school| school.id == school_id }
      procurement.standard_features_confirmed_at = Time.current

      if procurement.support_organisation && procurement.save
        redirect_to mis_review_path(procurement)
      else
        procurement.errors.add(:support_organisation, :inclusion) unless procurement.support_organisation
        render :requirements, status: :unprocessable_entity
      end
    end

    def review; end

    def calculate_quotes
      return redirect_to mis_quotes_path(procurement) if procurement.award

      if procurement.valid?
        Mis::CalculateQuotes.new(procurement).call
        redirect_to mis_quotes_path(procurement)
      else
        redirect_to mis_requirements_path(procurement), alert: "Complete the requirements before calculating prototype quotes."
      end
    end

    def quotes
      return redirect_to mis_review_path(procurement) unless procurement.quoted_at?

      @quotes = procurement.quotes.order(:total)
    end

    def buying_route
      @award = procurement.award || procurement.build_award
    end

    def update_buying_route
      @award = procurement.award || procurement.build_award
      return redirect_to existing_award_path if @award.completed_at?

      route = params.dig(:mis_award, :route)

      unless Mis::Award.routes.key?(route)
        @award.errors.add(:route, :inclusion)
        return render :buying_route, status: :unprocessable_entity
      end

      @award.update!(route:)
      redirect_to route == "direct_award" ? mis_award_details_path(procurement) : mis_further_competition_path(procurement)
    end

    def award_details
      @award = procurement.award
      redirect_to mis_buying_route_path(procurement) unless @award&.route_direct_award?
      @quotes = procurement.quotes.order(:total)
    end

    def update_award_details
      @award = procurement.award
      return redirect_to mis_buying_route_path(procurement) unless @award&.route_direct_award?

      @quotes = procurement.quotes.order(:total)
      attributes = award_params
      invalid_date = attributes.delete(:invalid_contract_start_on)
      @award.assign_attributes(attributes)
      @award.completed_at = Time.current

      if @award.save && !invalid_date
        redirect_to mis_contract_documents_path(procurement)
      else
        @award.errors.add(:contract_start_on, "must be a valid date") if invalid_date
        preserve_date_param(@award, :mis_award, :contract_start_on)
        render :award_details, status: :unprocessable_entity
      end
    end

    def further_competition
      @award = procurement.award
      redirect_to mis_buying_route_path(procurement) unless @award&.route_further_competition?
    end

    def update_further_competition
      @award = procurement.award
      return redirect_to mis_buying_route_path(procurement) unless @award&.route_further_competition?

      runner = params.dig(:mis_award, :further_competition_runner)
      unless Mis::Award.further_competition_runners.key?(runner)
        @award.errors.add(:further_competition_runner, :inclusion)
        return render :further_competition, status: :unprocessable_entity
      end

      @award.further_competition_runner = runner
      if runner == "buyer"
        @award.completed_at = Time.current
        if @award.save
          redirect_to mis_tender_pack_path(procurement)
        else
          render :further_competition, status: :unprocessable_entity
        end
      else
        @award.save!
        render :support_unavailable, status: :not_implemented
      end
    end

    def tender_pack
      @award = procurement.award
      redirect_to mis_buying_route_path(procurement) unless @award&.further_competition_runner_buyer?
    end

    def contract_documents
      @award = procurement.award
      redirect_to mis_buying_route_path(procurement) unless @award&.route_direct_award? && @award&.completed_at?
    end

    def sign_contract
      @award = procurement.award
      redirect_to mis_contract_documents_path(procurement) unless @award&.route_direct_award? && @award&.completed_at?
    end

  private

    attr_reader :procurement

    def check_capability_one
      head :not_found if Rails.env.production? || !Flipper.enabled?(:mis_c1_procurement)
    end

    def check_capability_two
      head :not_found if Rails.env.production? || !Flipper.enabled?(:mis_c2_award)
    end

    def load_procurement
      @procurement = current_user.mis_procurements.find(params[:id])
    end

    def require_quotes
      return if procurement.quoted_at?

      redirect_to mis_review_path(procurement)
    end

    def existing_award_path
      return mis_contract_documents_path(procurement) if procurement.award.route_direct_award?

      mis_tender_pack_path(procurement)
    end

    def procurement_params
      params.require(:mis_procurement).permit(
        :support_organisation_id,
        :pupil_count,
        :current_supplier,
        :contract_years,
        :extend_contract,
        :first_extension_years,
        :second_extension_years,
        selected_modules: [],
        selected_support_options: [],
      ).to_h.symbolize_keys.tap do |attributes|
        attributes[:selected_modules] = Array(attributes[:selected_modules]).reject(&:blank?)
        attributes[:selected_support_options] = Array(attributes[:selected_support_options]).reject(&:blank?)
      end
    end

    def award_params
      permitted = params.require(:mis_award).permit(
        :quote_id,
        :supplier_can_meet_dates,
        :implementation_contact_name,
        :implementation_contact_email,
        :current_contract_value,
        :current_contract_years,
      )
      date_parts = date_param(:mis_award, :contract_start_on)
      permitted[:contract_start_on] = if date_parts.values.all?(&:blank?)
                                        nil
                                      else
                                        Date.new(
                                          date_parts[:year].to_i,
                                          date_parts[:month].to_i,
                                          date_parts[:day].to_i,
                                        )
                                      end
      permitted
    rescue Date::Error, TypeError
      permitted[:contract_start_on] = nil
      permitted[:invalid_contract_start_on] = true
      permitted
    end

    def supported_schools
      urns = UserPresenter.new(current_user).supported_schools.map(&:urn)
      Support::Organisation.active.where(urn: urns).order(:name)
    end

    def remember_mis_referrer
      session.delete(:energy_onboarding)
      session.delete(:energy_case_tasks_path)
      session.delete(:faf_referrer)
      session.delete(:email_evaluator_link)
      session.delete(:email_school_buyer_link)
      session.delete(:evaluator_signin_link)
      session.delete(:school_buyer_signin_link)
      session[:mis_procurement] = true
    end
  end
end
