# frozen_string_literal: true

module SpecSupport
  class FakePdfField
    attr_reader :name, :value

    def initialize(name:, value:, flattened:)
      @name = name
      @value = value.nil? ? "" : value
      @flattened = flattened
    end

    def flattened?
      @flattened
    end
  end

  class FakePdfForms
    attr_reader :outputs

    def initialize
      @outputs = {}
    end

    def fill_form(_template, destination, field_values = {}, options = {})
      outputs[destination.to_s] = field_values.map do |name, value|
        FakePdfField.new(name: name.to_s, value:, flattened: options[:flatten] == true)
      end
    end

    def get_fields(path)
      outputs.fetch(path.to_s)
    end
  end
end
