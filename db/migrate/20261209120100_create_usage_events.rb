class CreateUsageEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :usage_events do |t|
      t.references :api_key, null: false, foreign_key: true, index: false
      t.string :endpoint, null: false
      t.string :operation
      t.integer :status, null: false
      t.integer :duration_ms
      t.datetime :created_at, null: false
    end
    add_index :usage_events, %i[api_key_id created_at]
  end
end
