class CreateWebhookLogs < ActiveRecord::Migration[8.0]
  def change
    create_table :webhook_logs do |t|
      t.string :event_type, null: false
      t.string :stripe_event_id, null: false
      t.integer :status, default: 0, null: false
      t.json :payload
      t.text :error_message

      t.timestamps
    end

    add_index :webhook_logs, :stripe_event_id, unique: true
    add_index :webhook_logs, :event_type
    add_index :webhook_logs, :status
  end
end
