class AssetManagementSetup < ActiveRecord::Migration[8.1]
  def self.up
    create_table :asset_types do |t|
      t.string  :name,          limit: 150, null: false
      t.text    :fields,        limit: 10.kilobytes, null: true
      t.string  :note,          limit: 250, null: true
      t.boolean :active,        null: false, default: true
      t.integer :updated_by_id, null: false
      t.integer :created_by_id, null: false
      t.timestamps limit: 3, null: false
    end
    add_index :asset_types, 'LOWER(name)', unique: true, name: 'index_asset_types_on_name'
    add_foreign_key :asset_types, :users, column: :created_by_id
    add_foreign_key :asset_types, :users, column: :updated_by_id

    create_table :assets do |t|
      t.string     :name,          limit: 150, null: false
      t.references :asset_type,    null: false, foreign_key: true
      t.references :organization,  null: true, foreign_key: { on_delete: :nullify }
      t.string     :serial_number, limit: 150, null: true
      t.text       :properties,    limit: 100.kilobytes, null: true
      t.string     :note,          limit: 5000, null: true
      t.boolean    :active,        null: false, default: true
      t.integer    :updated_by_id, null: false
      t.integer    :created_by_id, null: false
      t.timestamps limit: 3, null: false
    end
    add_index :assets, [:organization_id, :name]
    add_foreign_key :assets, :users, column: :created_by_id
    add_foreign_key :assets, :users, column: :updated_by_id

    Permission.create_if_not_exists(
      name:        'admin.asset',
      label:       'Assets',
      description: 'Manage assets and asset types.',
      preferences: { prio: 1355 }
    )
  end

  def self.down
    link_object = Link::Object.find_by(name: 'Asset')
    if link_object
      Link.where(link_object_source_id: link_object.id).or(Link.where(link_object_target_id: link_object.id)).delete_all
    end

    drop_table :assets
    drop_table :asset_types
    Permission.find_by(name: 'admin.asset')&.destroy
  end
end
