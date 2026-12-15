class AssetTicketField < ActiveRecord::Migration[8.1]
  SCREEN = { 'shown' => true, 'required' => false, 'item_class' => 'column' }.freeze

  def self.up
    ObjectManager::Attribute.add(
      force:         true,
      object:        'Ticket',
      name:          Asset::TICKET_FIELD,
      display:       'Asset',
      data_type:     'tree_select',
      data_option:   {
        'options'    => Asset.ticket_field_options,
        'default'    => '',
        'null'       => true,
        'nulloption' => true,
        'maxlength'  => 255,
        'translate'  => false,
      },
      editable:      false,
      active:        true,
      screens:       {
        'create_middle' => { 'ticket.customer' => SCREEN, 'ticket.agent' => SCREEN },
        'edit'          => { 'ticket.customer' => SCREEN, 'ticket.agent' => SCREEN },
      },
      position:      1200,
      to_create:     true,
      to_migrate:    true,
      to_delete:     false,
      to_config:     false,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute
    Setting.create_if_not_exists(
      title:       'Defines sync transaction backend.',
      name:        '0200_asset_field',
      area:        'Transaction::Backend::Sync',
      description: 'Links the asset selected in the ticket field to the ticket.',
      options:     {},
      state:       'Transaction::AssetField',
      preferences: { permission: ['admin'], validations: ['Setting::Validation::BackendClass'] },
      frontend:    false
    )
  end

  def self.down
    Setting.find_by(name: '0200_asset_field')&.destroy
    ObjectManager::Attribute.remove(object: 'Ticket', name: Asset::TICKET_FIELD, force: true)
    ObjectManager::Attribute.migration_execute
  end
end
