class AssetType extends App.ControllerSubContent
  @requiredPermission: 'admin.asset'
  header: __('Asset Types')

  constructor: ->
    super
    App.AssetType.refreshFieldOptions()

    @genericController = new App.ControllerGenericIndex(
      el: @el
      id: @id
      genericObject: 'AssetType'
      defaultSortBy: 'name'
      searchBar: true
      searchQuery: @search_query
      pageData:
        home: 'asset_types'
        object: __('Asset Type')
        objects: __('Asset Types')
        searchPlaceholder: __('Search for asset types')
        pagerAjax: true
        pagerBaseUrl: '#manage/asset_types/'
        pagerSelected: ( @page || 1 )
        pagerPerPage: 50
        navupdate: '#asset_types'
        buttons: [
          { name: __('New Asset Type'), 'data-type': 'new', class: 'btn--success' }
        ]
      container: @el.closest('.content')
      large: true
    )

  show: (params) =>
    App.AssetType.refreshFieldOptions()
    for key, value of params
      if key isnt 'el' && key isnt 'shown' && key isnt 'match'
        @[key] = value

    @genericController.paginate(@page || 1, params)

App.Config.set('AssetTypes', { prio: 2320, name: __('Asset Types'), parent: '#manage', target: '#manage/asset_types', controller: AssetType, permission: ['admin.asset'] }, 'NavBarAdmin')
