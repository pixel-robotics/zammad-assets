class AssetGenericIndex extends App.ControllerGenericIndex
  newControllerClass: ->
    App.AssetEdit

  search: ->
    @delay(
      =>
        query = @searchField.val()
        return if query is (@searchQuery || '')
        @navigate "#{@pageData.pagerBaseUrl}1/#{encodeURIComponent(query)}"
    , 300, 'search')

FILTER_TYPES =
  input:       'text'
  textarea:    'text'
  richtext:    'text'
  integer:     'text'
  select:      'list'
  tree_select: 'list'
  boolean:     'list'
  active:      'list'

DEFAULT_COLUMNS = ['name', 'asset_type_id', 'organization_id', 'serial_number']

growHeaderWidths = ->
  return if !@tableId || !@headers

  for header in @headers
    header.displayWidth = Math.max(@minColWidth, Math.floor(header.displayWidth))

  growable = _.reject(@headers, (header) -> header.unresizable)
  free     = @availableWidth - @getHeaderWidths()
  return true if !growable.length || free is 0 || free <= -@minColWidth

  change = Math.trunc(free / growable.length)
  for header in growable
    header.displayWidth = Math.max(@minColWidth, header.displayWidth + change)
  last = _.last(growable)
  last.displayWidth = Math.max(@minColWidth, last.displayWidth + @availableWidth - @getHeaderWidths())

  true

FILTER_MODELS =
  asset_type_id:   'AssetType'
  organization_id: 'Organization'

class App.AssetIndex extends App.Controller
  events:
    'contextmenu .js-tableBody tr[data-id]': 'showContextMenu'
    'click [data-type=columns]':             'toggleColumns'

  constructor: ->
    super
    return if !@permissionCheck(['ticket.agent', 'admin.asset'])

    @filters = {}
    @facets  = {}
    @html('<div class="main flex js-assetIndex"></div>')

    @columns = @userColumns()

    buttons = [{ name: __('Columns'), 'data-type': 'columns', class: 'btn' }]
    if @permissionCheck('admin.asset')
      buttons.push { name: __('New Asset'), 'data-type': 'new', class: 'btn--success' }

    @genericController = new AssetGenericIndex(
      el: @$('.js-assetIndex')
      genericObject: 'Asset'
      defaultSortBy: 'name'
      searchBar: true
      searchQuery: @search_query
      pageData:
        head: __('Assets')
        subHead: false
        object: __('Asset')
        objects: __('Assets')
        searchPlaceholder: __('Search by name, serial number, type or organization')
        pagerAjax: true
        pagerBaseUrl: '#assets/'
        pagerSelected: ( @page || 1 )
        pagerPerPage: 50
        navupdate: '#assets'
        buttons: buttons
        tableExtend:
          overview:       @columns
          minColWidth:    120
          calculateHeaderWidths: growHeaderWidths
          destroy:        false
          orderBy:        'name'
          orderDirection: 'ASC'
      container: @el
      editCallback: (item) => @navigate item.uiUrl()
      filterCallback: (activeFilters, params) => _.extend(params, @filters)
      renderCallback: @renderFilterToggles
    )

    @controllerBind('Asset:create Asset:update Asset:destroy', => @delay(@refreshFacets, 300, 'assetFacets'))
    @el[0].addEventListener('mousedown', @onHeaderMouseDown, true)
    @el[0].addEventListener('click', @onHeaderClick, true)

  filterHeaderColumn: (e) ->
    return if !(e.ctrlKey || e.metaKey || e.shiftKey)

    column = $(e.target).closest('th[data-column-key]').attr('data-column-key')
    return if !@filterType(column)

    column

  onHeaderMouseDown: (e) =>
    e.preventDefault() if e.shiftKey && @filterHeaderColumn(e)

  onHeaderClick: (e) =>
    column = @filterHeaderColumn(e)
    return if !column

    e.preventDefault()
    e.stopPropagation()
    if e.shiftKey
      @clearFilter(column)
    else if @floatingColumn isnt column
      @toggleFilterOf(column)

  filterType: (column) ->
    attribute = _.findWhere(App.Asset.configure_attributes, name: column)
    return if !attribute

    FILTER_TYPES[attribute.tag]

  userColumns: ->
    names = _.pluck(App.Asset.configure_attributes, 'name')
    for columns in [App.Session.get('preferences')?.asset_columns, App.Config.get('asset_default_columns'), DEFAULT_COLUMNS]
      columns = _.intersection(columns || [], names)
      return columns if !_.isEmpty(columns)
    ['name']

  toggleColumns: (e) =>
    e.preventDefault()
    e.stopPropagation()
    if @floatingColumns
      @hideFloating()
      return

    shown   = _.map(@columns, (name) -> _.findWhere(App.Asset.configure_attributes, name: name))
    hidden  = _.filter(App.Asset.configure_attributes, (attribute) => !_.contains(@columns, attribute.name))
    popover = $(App.view('asset/columns_popover')(
      columns:       _.compact(shown).concat(hidden)
      shown:         @columns
      canSetDefault: @permissionCheck('admin.asset')
    ))
    @showFloating(popover, 0, 0)
    @floatingColumns = true
    @floatingAnchor  = => @$('[data-type=columns]')[0]
    @positionFloating()

    popover.find('.js-columnList').sortable(
      axis:   'y'
      handle: '.js-columnHandle'
      update: => @columnsChanged(popover)
    )
    popover.on('change', 'input[type=checkbox]', => @columnsChanged(popover))
    popover.on('click', '.js-resetColumns', => @resetColumns(popover))
    popover.on('click', '.js-defaultColumns', => @saveDefaultColumns(popover))

  selectedColumns: (popover) ->
    popover.find('.js-columnList input[type=checkbox]:checked').map(-> @value).get()

  columnsChanged: (popover) =>
    columns = @selectedColumns(popover)
    return if _.isEmpty(columns)

    @setColumns(columns)
    @ajax(
      type:        'PUT'
      url:         "#{@apiPath}/users/preferences"
      data:        JSON.stringify(asset_columns: columns)
      processData: true
    )
    preferences = App.Session.get('preferences')
    preferences.asset_columns = columns if preferences

  resetColumns: (popover) =>
    preferences = App.Session.get('preferences')
    delete preferences.asset_columns if preferences
    @ajax(
      type:        'PUT'
      url:         "#{@apiPath}/users/preferences"
      data:        JSON.stringify(asset_columns: null)
      processData: true
    )
    @hideFloating()
    @setColumns(@userColumns())

  saveDefaultColumns: (popover) =>
    columns = @selectedColumns(popover)
    @ajax(
      type:        'PUT'
      url:         "#{@apiPath}/assets/default_columns"
      data:        JSON.stringify(columns: columns)
      processData: true
      success:     =>
        @notify(type: 'success', msg: __('These columns are now the default for all users.'), timeout: 2000)
    )

  setColumns: (columns) =>
    return if _.isEqual(columns, @columns)

    @columns = columns
    for column of @filters
      delete @filters[column] if !_.contains(@columns, column)

    @genericController.pageData.tableExtend.overview = @columns
    @genericController.table?.releaseController?()
    @genericController.table = undefined
    @genericController.render()

  clearFilter: (column) =>
    @hideFloating()
    return if _.isEmpty(@filters[column])

    delete @filters[column]
    @genericController.pageData.pagerSelected = 1
    @genericController.render()

  refreshFacets: =>
    @loadFacets(=>
      return if !@pruneFilters()

      @renderFilterToggles()
      @genericController.render()
    )

  loadFacets: (callback) =>
    @ajax(
      type:    'GET'
      url:     "#{@apiPath}/assets/facets"
      success: (data) =>
        @facets = data
        callback()
    )

  pruneFilters: =>
    changed = false
    for column of @filters
      continue if @filterType(column) isnt 'list'

      kept = _.intersection(@filters[column], @facets[column] || [])
      continue if kept.length is @filters[column].length

      changed = true
      if _.isEmpty(kept)
        delete @filters[column]
      else
        @filters[column] = kept
    changed

  renderFilterToggles: =>
    @keepTableHeaders()
    @fitTableWidth()
    @renderFilterEmptyState()

    for column in @columns
      continue if !@filterType(column)

      head = @$("th[data-column-key='#{column}'] .table-column-head")
      continue if !head.length

      existing = head.find('.js-assetFilterToggle')
      if existing.length
        existing.toggleClass('is-active', !_.isEmpty(@filters[column]))
        continue

      toggle = $(App.view('asset/filter_toggle')(column: column, active: !_.isEmpty(@filters[column])))
      toggle.on('click', @toggleFilter)
      head.append(toggle)

    @positionFloating()

  positionFloating: =>
    return if !@floating || !@floatingAnchor

    anchor = @floatingAnchor()
    return if !anchor

    rect  = anchor.getBoundingClientRect()
    width = @floating.children().first().outerWidth()
    @floating.css(left: Math.max(0, rect.right - width), top: rect.bottom)

  fitTableWidth: =>
    table = @genericController?.table
    element = @$('.table-overview table.table').first()
    return if !table || !element.length

    overview = @$('.table-overview')
    if !overview.data('assetScroll')
      overview.data('assetScroll', true).on('scroll', @positionFloating)

    width = table.getHeaderWidths()
    element.css('width', if width > table.availableWidth then "#{width}px" else '')

  renderFilterEmptyState: =>
    @$('.js-assetFilterEmpty').remove()
    return if _.isEmpty(@filters)
    return if @$('.js-tableBody tr[data-id]').length

    @$('.table-overview').append(App.view('asset/filter_empty')())

  keepTableHeaders: =>
    table = @genericController?.table
    return if !table || table.keepsHeaders

    table.keepsHeaders = true
    setHeaderWidths = table.setHeaderWidths
    table.setHeaderWidths = =>
      setHeaderWidths()
      @fitTableWidth()

    renderEmptyList = table.renderEmptyList
    table.renderEmptyList = =>
      return renderEmptyList() if _.isEmpty(@filters)

      table.renderTableFull()
      table.el.html()

  toggleFilter: (e) =>
    e.stopPropagation()
    @toggleFilterOf($(e.currentTarget).data('column'))

  toggleFilterOf: (column) =>
    if @floatingColumn is column
      @hideFloating()
      return

    return @openFilter(column) if @filterType(column) is 'text'

    @floatingColumn = column
    open = =>
      @loadFacets(=>
        return if @floatingColumn isnt column

        @genericController.render() if @pruneFilters()
        @openFilter(column)
      )
    model = FILTER_MODELS[column]
    if model then App[model].fetchFull(open) else open()

  openFilter: (column) =>
    popover = $(App.view('asset/filter_popover')(
      type:    @filterType(column)
      value:   @filters[column]
      options: @filterOptions(column)
    ))
    @showFloating(popover, 0, 0)
    @floatingColumn = column
    @floatingAnchor = => @$("th[data-column-key='#{column}']")[0]
    @positionFloating()

    popover.on('input', 'input[type=text]', => @delay((=> @applyFilter(column, popover)), 300, 'assetFilter'))
    popover.on('change', 'input[type=checkbox]', => @applyFilter(column, popover))
    popover.on('click', '.js-clearFilter', =>
      popover.find('input[type=text]').val('')
      popover.find('input[type=checkbox]').prop('checked', false)
      @applyFilter(column, popover)
    )
    popover.find('input[type=text]').trigger('focus')

  filterOptions: (column) =>
    attribute = _.findWhere(App.Asset.configure_attributes, name: column)
    options = switch
      when column is 'asset_type_id'
        _.map(App.AssetType.search(sortBy: 'name'), (type) -> { value: String(type.id), name: type.name })
      when column is 'organization_id'
        _.map(App.Organization.search(sortBy: 'name'), (organization) -> { value: String(organization.id), name: organization.name })
      when attribute.tag is 'active'
        [{ value: 'true', name: App.i18n.translatePlain(__('active')) }, { value: 'false', name: App.i18n.translatePlain(__('inactive')) }]
      else
        @flattenOptions(attribute.options, attribute.translate)

    noValue = if column is 'organization_id' then __('No organization') else __('No value')
    options.push({ value: 'none', name: App.i18n.translatePlain(noValue) })
    _.filter(options, (option) => _.contains(@facets[column] || [], option.value))

  flattenOptions: (options, translate, prefix = '') ->
    return [] if !options

    if !_.isArray(options)
      return _.map(options, (name, value) ->
        { value: String(value), name: prefix + (if translate then App.i18n.translatePlain(name) else name) }
      )

    _.flatten(_.map(options, (option) =>
      name = prefix + (if translate then App.i18n.translatePlain(option.name) else option.name)
      [{ value: String(option.value), name: name }].concat(@flattenOptions(option.children, translate, "#{name} › "))
    ))

  applyFilter: (column, popover) =>
    value = if @filterType(column) is 'text'
      popover.find('input[type=text]').val().trim()
    else
      popover.find('input[type=checkbox]:checked').map(-> @value).get()

    if _.isEmpty(value)
      delete @filters[column]
    else
      @filters[column] = value

    @$(".js-assetFilterToggle[data-column='#{column}']").toggleClass('is-active', !_.isEmpty(value))
    @genericController.pageData.pagerSelected = 1
    @genericController.render()

  showFloating: (element, left, top) =>
    @hideFloating()
    @floating = element.css(left: left, top: top)
    $('body').append(@floating)

    menu = @floating.children().first()
    if top + menu.outerHeight() > window.innerHeight
      @floating.css('top', Math.max(0, top - menu.outerHeight()))
    if left + menu.outerWidth() > window.innerWidth
      @floating.css('left', Math.max(0, window.innerWidth - menu.outerWidth() - 8))

    $(document).on('mousedown.assetFloating', (event) =>
      return if $(event.target).closest('.js-assetFloating, .js-assetFilterToggle, [data-type=columns]').length
      @hideFloating()
    )
    $(document).on('keydown.assetFloating', (event) =>
      @hideFloating() if event.keyCode is 27
    )
    $(window).on('resize.assetFloating', @positionFloating)

  hideFloating: =>
    $(document).off('.assetFloating')
    $(window).off('.assetFloating')
    @floating?.remove()
    @floating = undefined
    @floatingColumn = undefined
    @floatingColumns = undefined
    @floatingAnchor = undefined

  showContextMenu: (e) =>
    asset = App.Asset.findNative($(e.currentTarget).data('id'))
    return if !asset

    e.preventDefault()

    actions = @contextActions()
    menu = $(App.view('asset/context_menu')(actions: actions))
    @showFloating(menu, e.clientX, e.clientY)

    menu.on('click', '[data-asset-action]', (event) =>
      name = $(event.currentTarget).data('asset-action')
      @hideFloating()
      _.findWhere(actions, name: name).callback(asset)
    )

  contextActions: =>
    actions = [
      { name: 'open', display: __('Open'), icon: 'external', callback: (asset) => @navigate asset.uiUrl() }
    ]
    return actions if !@permissionCheck('admin.asset')

    actions.concat([
      { name: 'edit',   display: __('Edit'),       icon: 'pen',   callback: @editAsset }
      { name: 'link',   display: __('Link asset'), icon: 'chain', callback: @linkAsset }
      { name: 'delete', display: __('Delete'),     icon: 'trash', class: 'danger', callback: @destroyAsset }
    ])

  editAsset: (asset) =>
    new App.AssetEdit(
      id:        asset.id
      container: @el.closest('.content')
    )

  linkAsset: (asset) =>
    new App.AssetLinkModal(
      container:      @el.closest('.content')
      exclude:        [String(asset.id)]
      organizationId: asset.organization_id
      withLinkType:   true
      callback:       (assetId, linkType, done, fail) =>
        App.Asset.link(asset.id, 'Asset', assetId, linkType, done, fail)
    )

  destroyAsset: (asset) =>
    new App.ControllerConfirm(
      message:      __('Do you really want to delete this asset? Its links to tickets and other assets are removed as well.')
      buttonClass:  'btn--danger'
      buttonSubmit: __('Delete')
      container:    @el.closest('.content')
      callback:     =>
        asset.destroy(done: => App.TaskManager.remove("Asset-#{asset.id}"))
    )

  release: =>
    @el[0]?.removeEventListener('mousedown', @onHeaderMouseDown, true)
    @el[0]?.removeEventListener('click', @onHeaderClick, true)
    @hideFloating()

  url: ->
    '#assets'

  active: (state) =>
    return @shown if state is undefined
    @shown = state

  changed: ->
    false

  show: (params = {}) =>
    @title __('Assets'), true
    @navupdate '#assets'
    return if !@genericController

    @genericController.paginate(parseInt(params.page, 10) || 1, params)

class AssetIndexRouter extends App.ControllerPermanent
  @requiredPermission: ['ticket.agent', 'admin.asset']

  constructor: (params) ->
    super

    App.TaskManager.execute(
      key:        'Assets'
      controller: 'AssetIndex'
      params:
        page:         params.page
        search_query: params.search_query
      show:       true
      persistent: true
    )

App.Config.set('assets', AssetIndexRouter, 'Routes')
App.Config.set('assets/:page', AssetIndexRouter, 'Routes')
App.Config.set('assets/:page/:search_query', AssetIndexRouter, 'Routes')
App.Config.set('Assets', { prio: 1160, parent: '', name: __('Assets'), target: '#assets', key: 'Assets', permission: ['ticket.agent', 'admin.asset'], class: 'package' }, 'NavBar')
