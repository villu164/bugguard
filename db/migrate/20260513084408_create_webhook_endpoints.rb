class CreateWebhookEndpoints < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_endpoints, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :url

      t.timestamps
    end
  end
end
