module Mis
  class Procurement < ApplicationRecord
    self.table_name = "mis_procurements"

    CURRENT_SUPPLIERS = ["Example current supplier A", "Example current supplier B", "Other"].freeze
    MODULES = ["Finance", "Parent communications", "Timetabling"].freeze
    SUPPORT_OPTIONS = ["Training", "Telephone support"].freeze
    STANDARD_FEATURES = ["Pupil records", "Attendance", "Assessment"].freeze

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

    def demo_quotes?
      quotes.any?(&:demo_only?)
    end

  private

    def requirements_submitted?
      standard_features_confirmed_at.present?
    end

    def school_is_required_before_quote
      errors.add(:support_organisation, :blank) if requirements_submitted? && support_organisation.nil?
    end

    def selected_options_are_supported
      return unless requirements_submitted?

      errors.add(:selected_modules, :inclusion) unless (Array(selected_modules) - MODULES).empty?
      errors.add(:selected_support_options, :inclusion) unless (Array(selected_support_options) - SUPPORT_OPTIONS).empty?
    end
  end
end
