class CreateAgreements < ActiveRecord::Migration[8.1]
  def change
    create_table :agreements do |t|
      t.string :company_name, null: false
      t.integer :free_minutes, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :agreements, :company_name, unique: true
  end
end
