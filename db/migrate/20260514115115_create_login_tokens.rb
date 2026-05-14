class CreateLoginTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :login_tokens, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :token
      t.datetime :expires_at
      t.datetime :used_at

      t.timestamps
    end
    add_index :login_tokens, :token, unique: true
  end
end
