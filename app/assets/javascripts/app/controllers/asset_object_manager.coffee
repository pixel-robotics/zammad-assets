ASSET_SCREENS =
  'ticket.agent':
    view:
      shown: true
  'admin.asset':
    create:
      shown: true
      required: false
    edit:
      shown: true
      required: false
    view:
      shown: true

objectManagerAttribute = App.UiElement.object_manager_attribute
dataScreens = objectManagerAttribute.dataScreens

objectManagerAttribute.dataScreens = (attribute, localParams, params) ->
  return dataScreens.apply(@, arguments) if params?.object isnt 'Asset'

  init = !params.id
  if init
    for role, screenOptions of ASSET_SCREENS
      for screen, options of screenOptions
        for key, defaultValue of options
          params.screens ||= {}
          params.screens[screen] ||= {}
          params.screens[screen][role] ||= {}
          params.screens[screen][role][key] = defaultValue

  item = $(App.view('object_manager/screens')(
    attribute: attribute
    data:      ASSET_SCREENS
    params:    params
    init:      init
  ))
  item.find('.js-boolean').data('field-type', 'boolean')
  item
