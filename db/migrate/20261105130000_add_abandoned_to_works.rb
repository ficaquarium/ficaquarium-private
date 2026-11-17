class AddAbandonedToWorks < ActiveRecord::Migration[8.0]
  def change
    add_column :works, :abandoned, :boolean, default: false, null: false
  end
end
