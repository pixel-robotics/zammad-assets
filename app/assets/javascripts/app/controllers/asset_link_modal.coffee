class App.AssetLinkModal extends App.ControllerModal
  buttonClose: true
  buttonCancel: true
  buttonSubmit: __('Link')
  head: __('Link asset')
  shown: false

  @linkTypes:
    child:  __('Child of this asset')
    parent: __('Parent of this asset')
    normal: __('Related asset')

  constructor: ->
    super
    App.Asset.indexFull(=>
      @shown = true
      @render()
    )

  content: =>
    @form = new App.ControllerForm(
      model:     { configure_attributes: @formAttributes() }
      autofocus: true
    )
    @form.form

  formAttributes: =>
    attributes = [
      { name: 'asset_id', display: __('Asset'), tag: 'searchable_select', options: @assetOptions(), null: false },
    ]
    if @withLinkType
      attributes.push { name: 'link_type', display: __('Relation'), tag: 'select', options: @constructor.linkTypes, default: 'child', null: false, translate: true }
    attributes

  assetOptions: =>
    exclude = _.map(@exclude || [], (id) -> String(id))
    assets  = _.filter(App.Asset.all(), (asset) -> asset.active && !_.contains(exclude, String(asset.id)))

    preferred = (asset) =>
      return 0 if @organizationId && asset.organization_id is @organizationId
      1

    assets = _.sortBy(assets, (asset) -> [preferred(asset), (asset.organizationRecord()?.displayName() || ''), asset.name].join('\u0000'))

    _.map(assets, (asset) ->
      organization = asset.organizationRecord()?.displayName()
      { value: asset.id, name: if organization then "#{asset.name} (#{organization})" else asset.name }
    )

  onSubmit: (e) =>
    params = @formParam(e.target)
    if !params.asset_id
      @formValidate(form: e.target, errors: { asset_id: __('Please select an asset.') })
      return false

    @formDisable(e)
    @callback(params.asset_id, params.link_type || 'normal', =>
      @close()
    , (message) =>
      @formEnable(e)
      @form.showAlert(message)
    )
