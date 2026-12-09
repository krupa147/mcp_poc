class CreateApiKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :api_keys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :prefix, null: false
      t.string :key_digest, null: false
      t.integer :requests_per_minute, null: false, default: 60
      t.integer :monthly_quota
      t.datetime :last_used_at
      t.datetime :revoked_at
      t.timestamps
    end
    add_index :api_keys, :prefix, unique: true
    add_index :api_keys, :key_digest, unique: true
  end
end
