module Mis
  class Award < ApplicationRecord
    self.table_name = "mis_awards"

    belongs_to :procurement, class_name: "Mis::Procurement"
    belongs_to :quote, class_name: "Mis::Quote", optional: true

    enum :route, { direct_award: 0, further_competition: 1 }, prefix: true
    enum :supplier_can_meet_dates, { yes: 0, no: 1, not_discussed: 2 }, prefix: true
    enum :further_competition_runner, { buyer: 0, dfe_support: 1 }, prefix: true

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

  private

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
