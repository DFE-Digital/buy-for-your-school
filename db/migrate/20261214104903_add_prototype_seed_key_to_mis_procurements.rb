class AddPrototypeSeedKeyToMisProcurements < ActiveRecord::Migration[8.1]
  def change
    add_column :mis_procurements, :prototype_seed_key, :string
    add_index :mis_procurements, %i[user_id prototype_seed_key],
              unique: true,
              where: "prototype_seed_key IS NOT NULL",
              name: "index_mis_procurements_on_user_and_prototype_seed_key"
  end
end
