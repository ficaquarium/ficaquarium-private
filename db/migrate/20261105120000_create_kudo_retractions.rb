class CreateKudoRetractions < ActiveRecord::Migration[8.0]
  def change
    create_table :kudo_retractions do |t|
      t.integer :user_id, null: false
      t.string :commentable_type, null: false
      t.integer :commentable_id, null: false
      t.timestamps
    end
    add_index :kudo_retractions, [:user_id, :commentable_type, :commentable_id],
              unique: true, name: "index_kudo_retractions_on_user_and_commentable"
  end
end
