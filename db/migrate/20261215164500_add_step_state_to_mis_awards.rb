class AddStepStateToMisAwards < ActiveRecord::Migration[8.1]
  def up
    change_table :mis_awards, bulk: true do |t|
      t.string :current_step, null: false, default: "buying_route"
      t.jsonb :completed_steps, null: false, default: []
    end

    execute <<~SQL
      UPDATE mis_awards
      SET completed_steps = '["buying_route","supplier","supplier_availability","implementation_contact","current_contract"]'::jsonb,
          current_step = 'contract_documents'
      WHERE route = 0 AND completed_at IS NOT NULL AND supplier_can_meet_dates = 0
    SQL
    execute <<~SQL
      UPDATE mis_awards
      SET completed_steps = '["buying_route","further_competition"]'::jsonb,
          current_step = 'tender_pack'
      WHERE route = 1 AND further_competition_runner = 0 AND completed_at IS NOT NULL
    SQL
  end

  def down
    change_table :mis_awards, bulk: true do |t|
      t.remove :completed_steps, :current_step
    end
  end
end
