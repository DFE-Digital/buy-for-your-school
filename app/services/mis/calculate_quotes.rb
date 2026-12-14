module Mis
  class CalculateQuotes
    DEMO_RATES = {
      "Prototype MIS supplier A" => { annual_base: 1_200, per_pupil: 3, implementation: 2_500 },
      "Prototype MIS supplier B" => { annual_base: 1_600, per_pupil: 2, implementation: 1_800 },
      "Prototype MIS supplier C" => { annual_base: 900, per_pupil: 4, implementation: 3_000 },
    }.freeze

    def initialize(procurement)
      @procurement = procurement
    end

    def call
      raise ArgumentError, "Procurement must have a school before quotes are calculated" unless @procurement.support_organisation
      raise ArgumentError, "Procurement requirements must be submitted before quotes are calculated" unless @procurement.standard_features_confirmed_at
      raise ArgumentError, "Quotes cannot be recalculated after an award is started" if @procurement.award
      raise ArgumentError, "Procurement answers must be valid before quotes are calculated" unless @procurement.valid?

      Mis::Procurement.transaction do
        @procurement.quotes.destroy_all
        quotes = DEMO_RATES.map do |supplier, rates|
          annual = rates[:annual_base] +
            (rates[:per_pupil] * @procurement.pupil_count) +
            (Array(@procurement.selected_modules).size * 150) +
            (Array(@procurement.selected_support_options).size * 100)
          total = rates[:implementation] + (annual * @procurement.contract_years)

          @procurement.quotes.create!(
            supplier:,
            total:,
            demo_only: true,
            breakdown: {
              annual_estimate: annual,
              implementation_estimate: rates[:implementation],
              contract_years: @procurement.contract_years,
              prototype_only: true,
            },
          )
        end
        @procurement.update!(quoted_at: Time.current)
        quotes
      end
    end
  end
end
