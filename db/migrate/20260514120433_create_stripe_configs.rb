class CreateStripeConfigs < ActiveRecord::Migration[8.1]
  def change
    create_table :stripe_configs, id: :uuid do |t|
      t.string :public_key
      t.string :secret_key
      t.string :price_id
      t.string :webhook_secret

      t.timestamps
    end
  end
end
