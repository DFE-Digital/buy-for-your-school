# frozen_string_literal: true

module SpecSupport
  class FakeXlsxCell
    attr_reader :value

    def change_contents(value)
      @value = value.nil? ? "" : value
    end
  end

  class FakeXlsxWorksheet
    def initialize
      @rows = Hash.new do |rows, row_number|
        rows[row_number] = Array.new(60) { FakeXlsxCell.new }
      end
    end

    def [](row_number)
      @rows[row_number]
    end
  end
end
