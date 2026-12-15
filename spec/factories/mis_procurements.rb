FactoryBot.define do
  factory :mis_procurement, class: "Mis::Procurement" do
    association :user
    association :support_organisation, factory: :support_organisation
    current_supplier { "York MIS" }
    pupil_count { 300 }
    contract_years { 3 }
    extend_contract { false }
    selected_modules { [] }
    selected_support_options { [] }
    standard_features_confirmed_at { Time.current }
    completed_steps { Mis::Procurement::STEPS - %w[extension_lengths] }
    current_step { "review" }
  end
end
