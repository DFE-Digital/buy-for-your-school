class CreateMisProcurementTables < ActiveRecord::Migration[8.1]
  def change
    create_table :mis_procurements, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.references :support_organisation, type: :uuid, foreign_key: true
      t.string :current_supplier
      t.integer :pupil_count
      t.integer :contract_years
      t.boolean :extend_contract, null: false, default: false
      t.integer :first_extension_years
      t.integer :second_extension_years
      t.jsonb :selected_modules, null: false, default: []
      t.jsonb :selected_support_options, null: false, default: []
      t.datetime :standard_features_confirmed_at
      t.datetime :quoted_at

      t.timestamps
    end

    create_table :mis_quotes, id: :uuid do |t|
      t.references :procurement, type: :uuid, null: false, index: false, foreign_key: { to_table: :mis_procurements }
      t.string :supplier, null: false
      t.decimal :total, precision: 12, scale: 2, null: false
      t.jsonb :breakdown, null: false, default: {}
      t.boolean :demo_only, null: false, default: true

      t.timestamps
      t.index %i[procurement_id supplier], unique: true
    end

    create_table :mis_awards, id: :uuid do |t|
      t.references :procurement, type: :uuid, null: false, index: false, foreign_key: { to_table: :mis_procurements }
      t.references :quote, type: :uuid, foreign_key: { to_table: :mis_quotes }
      t.integer :route
      t.date :contract_start_on
      t.integer :supplier_can_meet_dates
      t.string :implementation_contact_name
      t.string :implementation_contact_email
      t.decimal :current_contract_value, precision: 12, scale: 2
      t.integer :current_contract_years
      t.integer :further_competition_runner
      t.datetime :over_threshold_acknowledged_at
      t.datetime :contract_generated_at
      t.datetime :completed_at

      t.timestamps
      t.index :procurement_id, unique: true
    end
  end
end
