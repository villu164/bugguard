class CreateSubmissions < ActiveRecord::Migration[8.1]
  def change
    create_table :submissions, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :reporter_email
      t.string :title
      t.text :description
      t.string :severity
      t.string :status

      t.timestamps
    end
  end
end
