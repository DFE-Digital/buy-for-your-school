module Mis
  class SeedPrototypeProcurements
    SCENARIOS = {
      "route-choice" => {
        pupil_count: 300,
        contract_years: 2,
      },
      "direct-award" => {
        pupil_count: 450,
        contract_years: 3,
      },
      "buyer-further-competition" => {
        pupil_count: 600,
        contract_years: 4,
      },
      "dfe-support-further-competition" => {
        pupil_count: 750,
        contract_years: 5,
      },
    }.freeze

    def initialize(user: nil, school: nil)
      @user = user
      @school = school
    end

    def call
      user, school = @user && @school ? [@user, @school] : eligible_user_and_school

      SCENARIOS.map do |key, attributes|
        procurement = Mis::Procurement.find_or_initialize_by(user:, prototype_seed_key: key)
        procurement.assign_attributes(
          support_organisation: school,
          current_supplier: Mis::Procurement::CURRENT_SUPPLIERS.first,
          pupil_count: attributes[:pupil_count],
          contract_years: attributes[:contract_years],
          extend_contract: true,
          first_extension_years: 1,
          second_extension_years: nil,
          selected_modules: %w[Finance],
          selected_support_options: %w[Helpline],
          completed_steps: Mis::Procurement::STEPS,
          current_step: "review",
          standard_features_confirmed_at: Time.current,
        )
        procurement.save!

        procurement.award&.destroy!
        procurement.association(:award).reset
        procurement.quotes.destroy_all
        procurement.update!(quoted_at: nil)
        quotes = Mis::CalculateQuotes.new(procurement).call
        seed_award(procurement, quotes, key)
        procurement
      end
    end

  private

    def eligible_user_and_school
      if ENV["DSI_USER_ID"].present?
        user = User.find_by!(dfe_sign_in_uid: ENV["DSI_USER_ID"])
        school = school_for(user)
        return [user, school] if school

        raise ArgumentError, "DSI_USER_ID must belong to a user with a supported primary or secondary school."
      end

      User.supported.find_each do |candidate_user|
        school = school_for(candidate_user)
        return [candidate_user, school] if school
      end

      raise ArgumentError, "No existing supported user and primary or secondary school found. Sign in with an eligible account first, or set DSI_USER_ID to an existing user's DfE Sign-in UID."
    end

    def school_for(user)
      urns = UserPresenter.new(user).supported_schools.map(&:urn)
      Support::Organisation.active
        .where(phase: %w[primary secondary], urn: urns)
        .order(:name)
        .first
    end

    def seed_award(procurement, quotes, key)
      case key
      when "direct-award"
        quote = quotes.find { |candidate| candidate.supplier == Mis::CalculateQuotes::DEMO_RATES.keys.second }
        procurement.create_award!(
          route: :direct_award,
          quote:,
          contract_start_on: Date.current.next_year.beginning_of_month,
          supplier_can_meet_dates: :yes,
          implementation_contact_name: "Prototype contact",
          implementation_contact_email: "prototype@example.test",
          current_contract_value: 10_000,
          current_contract_years: 3,
          completed_steps: Mis::Award::DIRECT_AWARD_STEPS,
          current_step: "contract_documents",
          completed_at: Time.current,
        )
      when "buyer-further-competition"
        procurement.create_award!(
          route: :further_competition,
          further_competition_runner: :buyer,
          completed_steps: Mis::Award::COMPETITION_STEPS,
          current_step: "tender_pack",
          completed_at: Time.current,
        )
      when "dfe-support-further-competition"
        procurement.create_award!(
          route: :further_competition,
          further_competition_runner: :dfe_support,
          completed_steps: Mis::Award::COMPETITION_STEPS,
          current_step: "request_support",
        )
      end
    end
  end
end
