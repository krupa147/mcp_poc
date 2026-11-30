class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :api_token_digest

      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :api_token_digest, unique: true
  end
end
