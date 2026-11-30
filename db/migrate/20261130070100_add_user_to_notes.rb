class AddUserToNotes < ActiveRecord::Migration[8.1]
  def change
    # Nullable at the DB level so existing rows don't break; the model requires it.
    add_reference :notes, :user, null: true, foreign_key: true
  end
end
