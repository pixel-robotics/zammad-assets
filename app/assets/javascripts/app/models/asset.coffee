class App.Asset extends App.Model
  @configure 'Asset', 'name', 'asset_type_id', 'organization_id', 'serial_number', 'note', 'active'
  @extend Spine.Model.Ajax
  @url: @apiPath + '/assets'
  @configure_attributes = [
    { name: 'name',            display: __('Name'),          tag: 'input',               type: 'text', limit: 150, null: false },
    { name: 'asset_type_id',   display: __('Type'),          tag: 'select',              relation: 'AssetType', null: false, nulloption: true, filter: { active: true } },
    { name: 'organization_id', display: __('Organization'),  tag: 'select',              relation: 'Organization', null: true, nulloption: true },
    { name: 'serial_number',   display: __('Serial number'), tag: 'input',               type: 'text', limit: 150, null: true },
    { name: 'note',            display: __('Note'),          tag: 'textarea',            rows: 3, limit: 5000, null: true },
    { name: 'active',          display: __('Active'),        tag: 'active',              default: true },
    { name: 'updated_at',      display: __('Updated'),       tag: 'datetime',            readonly: 1 },
  ]
  @configure_delete = true
  @configure_overview = [
    'name',
    'asset_type_id',
    'organization_id',
    'serial_number',
  ]

  uiUrl: ->
    "#asset/#{@id}"

  displayName: ->
    @name

  fullName: ->
    organization = @organizationRecord()
    return @name if !organization

    "#{organization.displayName()} › #{@name}"

  icon: ->
    'package'

  assetType: ->
    App.AssetType.findNative(@asset_type_id)

  organizationRecord: ->
    return if !@organization_id
    App.Organization.findNative(@organization_id)

  @baseFields: ['name', 'asset_type_id', 'organization_id', 'serial_number', 'note', 'active']

  @customAttributes: ->
    _.filter(@configure_attributes, (attribute) => !attribute.readonly && !_.contains(@baseFields, attribute.name))

  @attributeAllowed: (attribute, assetTypeId) ->
    return true if _.contains(@baseFields, attribute.name)
    _.contains(App.AssetType.findNative(assetTypeId)?.field_names || [], attribute.name)

  detailAttributes: ->
    skip = ['name', 'asset_type_id', 'organization_id', 'note', 'active']
    _.filter(App.Asset.configure_attributes, (attribute) =>
      return false if attribute.readonly || _.contains(skip, attribute.name)
      return false if attribute.screen?.view?.shown is false
      return false if !App.Asset.attributeAllowed(attribute, @asset_type_id)
      !_.isEmpty(@[attribute.name]?.toString())
    )

  @description = __('''
Assets are the things your tickets are about, for example robots, chargers or sensors.

Admins create assets and their types, and define the asset fields in Objects. Agents link assets to tickets in the Assets sidebar of a ticket.
''')

  @link: (assetId, linkObject, linkObjectValue, linkType, success, fail) ->
    @linkRequest('POST', assetId, linkObject, linkObjectValue, linkType, success, fail)

  @unlink: (assetId, linkObject, linkObjectValue, linkType, success, fail) ->
    @linkRequest('DELETE', assetId, linkObject, linkObjectValue, linkType, success, fail)

  @linkRequest: (type, assetId, linkObject, linkObjectValue, linkType, success, fail) ->
    App.Ajax.request(
      id:          "asset-link-#{assetId}-#{linkObject}-#{linkObjectValue}"
      type:        type
      url:         "#{@url}/#{assetId}/links"
      data:        JSON.stringify(link_object: linkObject, link_object_value: linkObjectValue, link_type: linkType)
      processData: true
      success:     -> success?()
      error:       (xhr) ->
        fail?(xhr.responseJSON?.error_human || xhr.responseJSON?.error || __('The link could not be saved.'))
    )

  @formAttributes: (assetTypeId) ->
    _.filter(@configure_attributes, (attribute) => !attribute.readonly && @attributeAllowed(attribute, assetTypeId))
