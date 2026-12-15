module Mis
  class Procurement < ApplicationRecord
    self.table_name = "mis_procurements"

    CURRENT_SUPPLIERS = ["York MIS", "York Corp", "Durham MIS", "Warwick MIS", "Chichester MIS"].freeze
    OPTIONAL_FEATURE_GROUPS = {
      "Student management and inclusion" => ["SEND", "In-depth behaviour module", "Attendance for detentions", "Lesson attendance", "Progress tracking", "Summative and formative progress tracking"],
      "Teaching and assessment" => ["Homework", "Seating plans", "Exams and assessments"],
      "Parent and pupil engagement" => ["Student portal", "Parent portal", "Parent communications", "Parents evenings", "Online payments"],
      "School operations" => ["Catering", "Meal register", "Clubs and trips", "Document storage"],
      "Leadership and administration" => ["HR", "Finance", "Timetabling and cover", "Multi-school dashboard"],
    }.freeze
    MODULES = OPTIONAL_FEATURE_GROUPS.values.flatten.freeze
    SUPPORT_OPTIONS = {
      "Helpline" => ["On-demand support", "Support using your MIS", "24/7 support"],
      "Bespoke training" => ["Tailored training", "On-site or remote sessions", "Role-specific guidance"],
      "Support services" => ["Additional support options", "Enhanced response arrangements", "Ongoing assistance"],
    }.freeze
    SUPPORT_DESCRIPTIONS = {
      "Helpline" => "Helps schools that need more support using a new MIS.",
      "Bespoke training" => "Helps schools give staff additional training.",
      "Support services" => "For schools that need extra support using their MIS.",
    }.freeze
    STANDARD_FEATURES = [
      "Attendance",
      "Administrative dashboards",
      "Admissions and transfers",
      "Mandatory behaviour tracking",
      "Pupil relationship mapping",
      "Reporting",
      "School census",
      "Staff data",
      "Standard safeguarding requirements",
      "Standard SEND requirements",
    ].freeze
    STEPS = %w[
      which_school
      pupil_numbers
      confirm_pupil_numbers
      current_supplier
      contract_length
      contract_extension
      extension_lengths
      standard_features
      optional_features
      extra_support
    ].freeze

    belongs_to :user
    belongs_to :support_organisation, class_name: "Support::Organisation", optional: true
    has_many :quotes, class_name: "Mis::Quote", dependent: :destroy
    has_one :award, class_name: "Mis::Award", dependent: :destroy

    validates :pupil_count, numericality: { only_integer: true, greater_than: 0 }, if: :requirements_submitted?
    validates :current_supplier, inclusion: { in: CURRENT_SUPPLIERS }, if: :requirements_submitted?
    validates :contract_years, inclusion: { in: 1..6 }, if: :requirements_submitted?
    validates :first_extension_years, inclusion: { in: 1..3 }, if: -> { requirements_submitted? && extend_contract? }
    validates :second_extension_years, inclusion: { in: 1..3 }, allow_nil: true, if: :requirements_submitted?
    validate :school_is_required_before_quote
    validate :selected_options_are_supported

    validates :support_organisation, presence: true, on: :which_school
    validates :pupil_count, numericality: { only_integer: true, greater_than: 0 }, on: :pupil_numbers
    validates :pupil_count, presence: true, on: :confirm_pupil_numbers
    validates :current_supplier, inclusion: { in: CURRENT_SUPPLIERS }, on: :current_supplier
    validates :contract_years, inclusion: { in: 1..6 }, on: :contract_length
    validates :extend_contract, inclusion: { in: [true, false] }, on: :contract_extension
    validates :first_extension_years, inclusion: { in: 1..3 }, on: :extension_lengths
    validates :second_extension_years, inclusion: { in: 1..3 }, allow_nil: true, on: :extension_lengths
    validate :optional_features_answered, on: :optional_features

    attr_writer :no_optional_features

    # Reflects a previously saved "none" answer when the step is revisited.
    def no_optional_features
      return @no_optional_features unless @no_optional_features.nil?

      Array(completed_steps).include?("optional_features") && Array(selected_modules).empty?
    end

    def self.step_for(slug)
      STEPS.find { |step| step == slug.to_s.underscore }
    end

    def applicable_steps
      extend_contract? ? STEPS : STEPS - %w[extension_lengths]
    end

    def next_step(step)
      applicable_steps[applicable_steps.index(step).to_i + 1] || "review"
    end

    def previous_step(step)
      index = applicable_steps.index(step).to_i
      applicable_steps[index - 1] if index.positive?
    end

    # A step is reachable once every step before it has been answered.
    def step_reachable?(step)
      applicable_steps.include?(step) &&
        (resume_step == "review" || applicable_steps.index(step) <= applicable_steps.index(resume_step))
    end

    def requirements_complete?
      (applicable_steps - Array(completed_steps)).empty?
    end

    def resume_step
      applicable_steps.find { |step| Array(completed_steps).exclude?(step) } || "review"
    end

    def complete_step!(step)
      self.completed_steps = Array(completed_steps) | [step]
      self.standard_features_confirmed_at = Time.current if step == "standard_features"
      self.current_step = resume_step
      save!
    end

    def demo_quotes?
      quotes.any?(&:demo_only?)
    end

  private

    def optional_features_answered
      errors.add(:selected_modules, :blank) if Array(selected_modules).empty? && !no_optional_features
    end

    def requirements_submitted?
      standard_features_confirmed_at.present?
    end

    def school_is_required_before_quote
      errors.add(:support_organisation, :blank) if requirements_submitted? && support_organisation.nil?
    end

    def selected_options_are_supported
      return unless requirements_submitted?

      errors.add(:selected_modules, :inclusion) unless (Array(selected_modules) - MODULES).empty?
      errors.add(:selected_support_options, :inclusion) unless (Array(selected_support_options) - SUPPORT_OPTIONS.keys).empty?
    end
  end
end
