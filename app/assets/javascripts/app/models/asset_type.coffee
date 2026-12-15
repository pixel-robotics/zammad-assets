class App.AssetType extends App.Model
  @configure 'AssetType', 'name', 'field_names', 'note', 'active'
  @extend Spine.Model.Ajax
  @url: @apiPath + '/asset_types'
  @configure_attributes = [
    { name: 'name',        display: __('Name'),    tag: 'input',    type: 'text', limit: 150, null: false },
    { name: 'field_names', display: __('Fields'),  tag: 'checkbox', options: {}, null: true, translate: false, help: __('The asset fields shown for assets of this type. Asset fields are defined in Objects.') },
    { name: 'note',        display: __('Note'),    tag: 'input',    type: 'text', limit: 250, null: true },
    { name: 'active',      display: __('Active'),  tag: 'active',   default: true },
    { name: 'updated_at',  display: __('Updated'), tag: 'datetime', readonly: 1 },
  ]
  @configure_delete = true
  @configure_overview = [
    'name',
    'field_names',
    'note',
  ]

  @description = __('''
Asset types describe what kind of things your assets are, for example robots, chargers or sensors.

Each type shows the asset fields selected for it. Asset fields are defined in Objects.
''')

  load: (params) ->
    if params && !_.has(params, 'field_names') && _.has(params, 'name')
      params = _.extend({}, params, field_names: [])
    super(params)

  @refreshFieldOptions: ->
    options = {}
    options[attribute.name] = attribute.display for attribute in App.Asset.customAttributes()

    attribute = _.findWhere(@configure_attributes, name: 'field_names')
    attribute.options = options
    attribute.default = _.keys(options)
