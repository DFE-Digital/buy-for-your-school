class Energy::OnboardingCaseOrganisation < ApplicationRecord
  belongs_to :onboarding_case, class_name: "Energy::OnboardingCase", foreign_key: "energy_onboarding_case_id"

  after_save :update_support_case_timestamp

  # An onboarding organisation can be one of:
  #   1. A single school         --> polymorphic association to Support::Organisation
  #   2. A school within a trust --> polymorphic association to Support::Organisation
  #   3. A trust itself          --> polymorphic association to Support::EstablishmentGroup
  belongs_to :onboardable, polymorphic: true

  # The type of trust the user selected at the start of the journey (the school is still the onboardable).
  # Nil when the user selected a school.
  enum :selected_trust_type, { sat: 0, mat: 1 }, prefix: true

  has_many :gas_meters, class_name: "Energy::GasMeter", foreign_key: "energy_onboarding_case_organisation_id"
  has_many :electricity_meters, class_name: "Energy::ElectricityMeter", foreign_key: "energy_onboarding_case_organisation_id"

  # Energy type
  #   electricity       - Electricity only
  #   gas               - Gas only
  #   electricity_gas   - Gas and electricity
  enum :switching_energy_type, { electricity: 0, gas: 1, gas_electricity: 2 }, prefix: true

  # Current suppliers
  #
  #   british_gas     - British Gas
  #   edf_energy      - EDF Energy
  #   eon_next        - E.ON Next
  #   scottish_power   - Scottish Power
  #   ovo_energy      - OVO Energy
  #   octopus_energy  - Octopus Energy
  #   other           - Other

  CURRENT_SUPPLIERS = {
    british_gas: 0,
    edf_energy: 1,
    eon_next: 2,
    scottish_power: 3,
    ovo_energy: 4,
    octopus_energy: 5,
    other: 6,
  }.freeze

  enum :gas_current_supplier, CURRENT_SUPPLIERS, prefix: true
  enum :electric_current_supplier, CURRENT_SUPPLIERS, prefix: true

  GAS_SINGLE_MULTI = {
    single: 0,
    multi: 1,
  }.freeze

  enum :gas_single_multi, GAS_SINGLE_MULTI, prefix: true

  ELECTRICITY_SINGLE_MULTI = {
    single: 0,
    multi: 1,
  }.freeze

  # Electricity meter type type
  #   single  - Single meter
  #   multi   - Multi meter
  enum :electricity_meter_type, ELECTRICITY_SINGLE_MULTI, prefix: true

  BILLING_PAYMENT_METHOD = {
    bacs: 0,
    direct_debit: 1,
  }.freeze

  BILLING_PAYMENT_TERMS = {
    days14: 0,
    days21: 1,
    days28: 2,
    days30: 3,
  }.freeze

  BILLING_INVOICING_METHOD = {
    email: 0,
    paper: 1,
  }.freeze

  enum :billing_payment_method, BILLING_PAYMENT_METHOD, prefix: true
  enum :billing_payment_terms, BILLING_PAYMENT_TERMS, prefix: true
  enum :billing_invoicing_method, BILLING_INVOICING_METHOD, prefix: true

  def part_of_a_trust?
    onboardable_type == "Support::Organisation" && onboardable.trust_code.present?
  end

  def trust_organisation
    Support::EstablishmentGroup.find_by_uid(onboardable.trust_code) if part_of_a_trust?
  end

  def single_academy_trust
    onboardable.single_academy_trust if onboardable_type == "Support::Organisation"
  end

  # For a school in a Single Academy Trust, the SAT is the legal entity (Education Provider)
  # and the school is the energy supply site.
  def education_provider
    single_academy_trust || onboardable
  end

  # Name shown in the journey: the SAT's name when the user selected the SAT, otherwise the school's name
  def display_name
    @display_name ||= (selected_trust_type_sat? && single_academy_trust&.name) || name
  end

  delegate :name, to: :onboardable

  def update_support_case_timestamp
    onboarding_case&.support_case&.touch if onboarding_case.present?
  end
end
