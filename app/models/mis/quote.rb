module Mis
  class Quote < ApplicationRecord
    self.table_name = "mis_quotes"

    belongs_to :procurement, class_name: "Mis::Procurement"
    has_one :award, class_name: "Mis::Award", dependent: :nullify

    validates :supplier, :total, presence: true
  end
end
