module Mis
  class Award < ApplicationRecord
    self.table_name = "mis_awards"

    DIRECT_AWARD_STEPS = %w[buying_route supplier supplier_availability implementation_contact current_contract].freeze
    COMPETITION_STEPS = %w[buying_route further_competition].freeze
    STEPS = (DIRECT_AWARD_STEPS + COMPETITION_STEPS + %w[request_support]).uniq.freeze

    belongs_to :procurement, class_name: "Mis::Procurement"
    belongs_to :quote, class_name: "Mis::Quote", optional: true

    enum :route, { direct_award: 0, further_competition: 1 }, prefix: true, validate: { allow_nil: true }
    enum :supplier_can_meet_dates, { yes: 0, no: 1, not_discussed: 2 }, prefix: true, validate: { allow_nil: true }
    enum :further_competition_runner, { buyer: 0, dfe_support: 1 }, prefix: true, validate: { allow_nil: true }

    validates :route, presence: true
    validates :quote_id, presence: true, if: :direct_award_completed?
    validates :contract_start_on, :supplier_can_meet_dates,
              :implementation_contact_name, :implementation_contact_email,
              presence: true, if: :direct_award_completed?
    validates :implementation_contact_email, format: { with: URI::MailTo::EMAIL_REGEXP },
                                             allow_blank: true
    validates :current_contract_value, numericality: { greater_than_or_equal_to: 0 },
                                       allow_nil: true
    validates :current_contract_years, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :further_competition_runner, presence: true, if: :further_competition_completed?
    validate :quote_belongs_to_procurement

    validates :quote_id, presence: true, on: :supplier
    validates :supplier_can_meet_dates, presence: true, on: :supplier_availability
    validate :contract_start_date_is_valid, on: :supplier_availability
    validates :implementation_contact_name, :implementation_contact_email, presence: true, on: :implementation_contact
    validates :further_competition_runner, presence: true, on: :further_competition

    attr_writer :contract_start_on_input

    def contract_start_on_input
      @contract_start_on_input || contract_start_on
    end

    def self.step_for(slug)
      STEPS.find { |step| step == slug.to_s.underscore }
    end

    def applicable_steps
      return DIRECT_AWARD_STEPS if route_direct_award?
      return COMPETITION_STEPS + %w[request_support] if further_competition_runner_dfe_support? && route_further_competition?
      return COMPETITION_STEPS if route_further_competition?

      %w[buying_route]
    end

    def resume_step
      applicable_steps.each do |step|
        return step if completed_steps.exclude?(step)
        return step if step == "supplier_availability" && !supplier_can_meet_dates_yes?
      end
      return "support_confirmation" if route_further_competition? && further_competition_runner_dfe_support?

      route_direct_award? ? "contract_documents" : "tender_pack"
    end

    def step_reachable?(step)
      return false unless applicable_steps.include?(step)

      next_index = applicable_steps.index(resume_step) || applicable_steps.length
      applicable_steps.index(step) <= next_index
    end

    def previous_step(step)
      index = applicable_steps.index(step)
      applicable_steps[index - 1] if index&.positive?
    end

    def ready_for_documents?
      route_direct_award? && resume_step == "contract_documents" && completed_at.present?
    end

    def ready_for_tender_pack?
      route_further_competition? && further_competition_runner_buyer? && resume_step == "tender_pack" && completed_at.present?
    end

    def support_request_simulated?
      route_further_competition? && further_competition_runner_dfe_support? && resume_step == "support_confirmation" && completed_at.present?
    end

    def complete_step!(step)
      self.completed_steps |= [step]
      self.current_step = resume_step
      self.completed_at = %w[contract_documents tender_pack support_confirmation].include?(current_step) ? Time.current : nil
      save!(context: step.to_sym)
    end

    def reset_route_progress
      assign_attributes(
        completed_steps: [],
        quote: nil,
        contract_start_on: nil,
        supplier_can_meet_dates: nil,
        implementation_contact_name: nil,
        implementation_contact_email: nil,
        current_contract_value: nil,
        current_contract_years: nil,
        further_competition_runner: nil,
        completed_at: nil,
        contract_generated_at: nil,
        over_threshold_acknowledged_at: nil,
      )
    end

    def reset_supplier_availability
      self.completed_steps -= %w[supplier_availability]
      assign_attributes(contract_start_on: nil, supplier_can_meet_dates: nil, completed_at: nil, contract_generated_at: nil)
    end

  private

    def contract_start_date_is_valid
      errors.add(:contract_start_on_input, :invalid) unless contract_start_on
    end

    def quote_belongs_to_procurement
      return if quote_id.blank? || Mis::Quote.exists?(id: quote_id, procurement_id:)

      errors.add(:quote_id, :invalid)
    end

    def direct_award_completed?
      route_direct_award? && completed_at.present?
    end

    def further_competition_completed?
      route_further_competition? && completed_at.present?
    end
  end
end
