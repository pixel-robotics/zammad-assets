class App.AssetEdit extends App.ControllerModal
  buttonClose: true
  buttonCancel: true
  buttonSubmit: true
  shown: false

  constructor: ->
    super
    App.AssetType.indexFull(=>
      App.Organization.indexFull(=>
        @shown = true
        @render()
      )
    )

  content: =>
    @headPrefix = if @id then __('Edit') else __('New')
    @head       = __('Asset')
    @values ||= if @id then App.Asset.find(@id).attributes() else (@item || {})

    @controller = new App.ControllerForm(
      model:     { configure_attributes: App.Asset.formAttributes(@values.asset_type_id), className: 'Asset' }
      params:    @values
      screen:    if @id then 'edit' else 'create'
      autofocus: true
      handlers:  [@typeChanged]
    )
    @controller.form

  typeChanged: (params, attribute) =>
    return if attribute.name isnt 'asset_type_id'
    return if String(params.asset_type_id || '') is String(@values.asset_type_id || '')

    @values = _.extend({}, @values, params)
    @update()

  onSubmit: (e) =>
    params = @formParam(e.target)

    object = if @id then App.Asset.find(@id) else new App.Asset
    object.load(params)

    errors = object.validate(controllerForm: @controller)
    if !_.isEmpty(errors)
      @formValidate(form: e.target, errors: errors)
      return false

    @formDisable(e)
    ui = @
    object.save(
      done: ->
        ui.callback?(App.Asset.fullLocal(@id))
        ui.close()
      fail: (settings, details) ->
        ui.formEnable(e)
        ui.controller.showAlert(details.error_human || details.error || __('The asset could not be saved.'))
    )
