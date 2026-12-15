class SidebarAsset extends App.Controller
  sidebarItem: =>
    return if !@ticket || @ticket.currentView() isnt 'agent'
    return if !@permissionCheck(['ticket.agent', 'admin.asset'])

    @item = {
      name: 'asset'
      badgeIcon: 'package'
      sidebarHead: __('Assets')
      sidebarCallback: @showAssets
      sidebarActions: [
        {
          title:    __('Link asset')
          name:     'asset-link'
          callback: @linkAsset
        },
      ]
    }
    @item

  showAssets: (el) =>
    @el = el
    @fetch()

  reload: =>
    @fetch() if @el

  fetch: =>
    @ajax(
      id:   "asset-sidebar-#{@ticket.id}"
      type: 'GET'
      url:  "#{@apiPath}/links"
      data:
        link_object:       'Ticket'
        link_object_value: @ticket.id
      processData: true
      success: (data) =>
        App.Collection.loadAssets(data.assets)
        @assetIds = _.map(_.filter(data.links, (link) -> link.link_object is 'Asset'), (link) -> link.link_object_value)
        @render()
    )

  render: =>
    assets = _.sortBy(_.compact(_.map(@assetIds, (id) -> App.Asset.findNative(id))), 'name')
    list = $(App.view('asset/sidebar')(assets: assets))
    list.on('click', '.js-unlink', (e) =>
      e.preventDefault()
      assetId = $(e.currentTarget).data('asset-id')
      App.Asset.unlink(assetId, 'Ticket', @ticket.id, 'normal', @fetch, (message) =>
        @notify(type: 'error', msg: message)
      )
    )
    @html(list)

  linkAsset: =>
    new App.AssetLinkModal(
      container:      @el.closest('.content')
      exclude:        @assetIds
      organizationId: @ticket.organization_id
      callback:       (assetId, linkType, done, fail) =>
        App.Asset.link(assetId, 'Ticket', @ticket.id, 'normal', =>
          done()
          @fetch()
        , fail)
    )

App.Config.set('550-Asset', SidebarAsset, 'TicketZoomSidebar')
