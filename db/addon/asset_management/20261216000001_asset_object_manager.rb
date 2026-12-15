class AssetObjectManager < ActiveRecord::Migration[8.1]
  ALL     = { '-all-' => { shown: true, required: false } }.freeze
  MANAGED = { 'admin.asset' => { shown: true, required: false } }.freeze
  VIEW    = { '-all-' => { shown: true } }.freeze

  BASE_ATTRIBUTES = [
    { name: 'name', display: 'Name', data_type: 'input', position: 100, editable: false,
      data_option: { type: 'text', maxlength: 150, null: false, item_class: '' },
      screens: { create: { '-all-' => { shown: true, required: true } }, edit: { '-all-' => { shown: true, required: true } }, view: VIEW } },
    { name: 'asset_type_id', display: 'Type', data_type: 'select', position: 200, editable: false,
      data_option: { relation: 'AssetType', nulloption: true, null: false, default: '', options: {}, translate: false },
      screens: { create: { '-all-' => { shown: true, required: true } }, edit: { '-all-' => { shown: true, required: true } }, view: VIEW } },
    { name: 'organization_id', display: 'Organization', data_type: 'select', position: 300, editable: false,
      data_option: { relation: 'Organization', nulloption: true, null: true, default: '', options: {}, translate: false },
      screens: { create: ALL, edit: ALL, view: VIEW } },
    { name: 'serial_number', display: 'Serial number', data_type: 'input', position: 400, editable: true,
      data_option: { type: 'text', maxlength: 150, null: true, item_class: '' },
      screens: { create: MANAGED, edit: MANAGED, view: VIEW } },
    { name: 'note', display: 'Note', data_type: 'textarea', position: 1500, editable: true,
      data_option: { type: 'textarea', maxlength: 5000, null: true, rows: 3 },
      screens: { create: MANAGED, edit: MANAGED, view: VIEW } },
    { name: 'active', display: 'Active', data_type: 'active', position: 1600, editable: false,
      data_option: { null: true, default: true, permission: ['admin.asset'] },
      screens: { create: { '-all-' => { null: false } }, edit: { '-all-' => { null: false } }, view: { '-all-' => { shown: false } } } },
  ].freeze

  def self.up
    ObjectLookup.by_name('Asset')
    BASE_ATTRIBUTES.each { |attribute| add_attribute(attribute, to_create: false) }

    fields = type_fields
    fields.each_value.with_index do |field, index|
      add_attribute(field_attribute(field, 500 + (index * 10)), to_create: true)
    end
    ObjectManager::Attribute.migration_execute(false)
    Asset.reset_column_information

    copy_property_values(fields)
    add_column :asset_types, :field_names, :text, null: true
    type_rows.each do |id, text|
      names = parse_fields(text).filter_map { |label, _options| fields.dig(label, :name) }
      execute("UPDATE asset_types SET field_names = #{connection.quote(names.to_json)} WHERE id = #{id.to_i}")
    end

    remove_column :asset_types, :fields
    remove_column :assets, :properties
    Asset.reset_column_information
    AssetType.reset_column_information

    Setting.create_if_not_exists(
      title:       'Asset list columns',
      name:        'asset_default_columns',
      area:        'Asset::Base',
      description: 'Default columns of the asset list.',
      options:     {},
      state:       %w[name asset_type_id organization_id serial_number],
      preferences: { permission: ['admin.asset'] },
      frontend:    true
    )
  end

  def self.down
    Setting.find_by(name: 'asset_default_columns')&.destroy
    add_column :assets, :properties, :text, limit: 100.kilobytes, null: true
    add_column :asset_types, :fields, :text, limit: 10.kilobytes, null: true
    remove_column :asset_types, :field_names

    object_lookup_id = ObjectLookup.by_name('Asset')
    base = BASE_ATTRIBUTES.pluck(:name)
    ObjectManager::Attribute.where(object_lookup_id: object_lookup_id).find_each do |attribute|
      remove_column :assets, attribute.name if base.exclude?(attribute.name) && column_exists?(:assets, attribute.name)
      attribute.destroy
    end
  end

  def self.add_attribute(attribute, to_create:)
    ObjectManager::Attribute.add(
      attribute.merge(
        force:         true,
        object:        'Asset',
        active:        true,
        to_create:     to_create,
        to_migrate:    to_create,
        to_delete:     false,
        to_config:     false,
        created_by_id: 1,
        updated_by_id: 1,
      )
    )
  end

  def self.type_fields
    fields = {}
    type_rows.each do |_id, text|
      parse_fields(text).each do |label, options|
        fields[label] ||= { label: label, name: field_name(label, fields), options: [] }
        fields[label][:options] |= options
      end
    end
    fields
  end

  def self.type_rows
    connection.select_rows('SELECT id, fields FROM asset_types')
  end

  def self.parse_fields(text)
    (text || '').split(%r{\r?\n}).filter_map do |line|
      label, values = line.split(':', 2)
      label = label.to_s.strip
      next if label.blank?

      [label, values.to_s.split(',').map(&:strip).compact_blank]
    end
  end

  def self.field_name(label, fields)
    base = label.parameterize(separator: '_').presence || 'field'
    base = "field_#{base}" if !base.match?(%r{\A[a-z]})
    taken = Asset.column_names + fields.values.pluck(:name)
    name = base
    name = "#{base}_#{taken.count { |column| column.start_with?(base) }}" while taken.include?(name)
    name
  end

  def self.field_attribute(field, position)
    if field[:options].empty?
      { name: field[:name], display: field[:label], data_type: 'input', position: position, editable: true,
        data_option: { type: 'text', maxlength: 250, null: true, item_class: '' },
        screens: { create: MANAGED, edit: MANAGED, view: VIEW } }
    else
      { name: field[:name], display: field[:label], data_type: 'select', position: position, editable: true,
        data_option: { options: field[:options].index_with(&:itself), default: '', null: true, nulloption: true, translate: false, maxlength: 255 },
        screens: { create: MANAGED, edit: MANAGED, view: VIEW } }
    end
  end

  def self.copy_property_values(fields)
    return if fields.empty?

    Asset.connection.select_rows('SELECT id, properties FROM assets WHERE properties IS NOT NULL').each do |id, raw|
      properties = YAML.safe_load(raw, permitted_classes: [ActiveSupport::HashWithIndifferentAccess, Symbol]) || {}
      values = fields.values.each_with_object({}) do |field, result|
        value = properties[field[:label]].presence
        result[field[:name]] = value if value
      end
      Asset.where(id: id).update_all(values) if values.present?
    end
  end
end
