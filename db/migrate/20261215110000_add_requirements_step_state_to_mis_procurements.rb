class AddRequirementsStepStateToMisProcurements < ActiveRecord::Migration[8.1]
  def change
    change_table :mis_procurements, bulk: true do |t|
      t.string :current_step, null: false, default: "which_school"
      t.jsonb :completed_steps, null: false, default: []
      t.change_null :extend_contract, true
      t.change_default :extend_contract, from: false, to: nil
    end
  end
end
