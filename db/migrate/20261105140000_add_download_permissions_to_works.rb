class AddDownloadPermissionsToWorks < ActiveRecord::Migration[8.0]
  def change
    add_column :works, :download_permissions, :integer, limit: 1, default: 1, null: false
  end
end
