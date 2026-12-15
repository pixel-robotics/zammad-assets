class App.AssetZoom extends App.Controller
  @extend App.PopoverProvidable
  @registerPopovers 'Ticket'

  events:
    'click .js-linkAsset':      'linkAsset'
    'click .js-unlink':         'unlink'
    'click .js-tickets .js-delete': 'unlink'

  constructor: (params) ->
    super
    @links = []

    @controllerBind('Asset:update Asset:touch', (data) =>
      return if !data || String(data.id) isnt String(@asset_id)
      @delay(@load, 300, "asset-zoom-#{@asset_id}")
    )
    @controllerBind('Asset:destroy', (data) =>
      return if !data || String(data.id) isnt String(@asset_id)
      @renderNotFound()
    )

    @load()

  meta: =>
    meta =
      url:       @url()
      id:        @asset_id
      iconClass: 'package'

    if App.Asset.exists(@asset_id)
      asset      = App.Asset.find(@asset_id)
      meta.head  = asset.fullName()
      meta.title = asset.fullName()
      meta.active = asset.active
    meta

  url: =>
    "#asset/#{@asset_id}"

  show: =>
    @navupdate(url: '#assets', type: 'menu')

  changed: ->
    false

  load: =>
    @ajax(
      id:   "asset-links-#{@asset_id}"
      type: 'GET'
      url:  "#{@apiPath}/assets/#{@asset_id}/links"
      success: (data) =>
        App.Collection.loadAssets(data.assets)
        @links = data.links
        @render()
      error: (xhr, status) =>
        return if status is 'abort'
        @renderNotFound()
    )

  renderNotFound: =>
    @renderScreenNotFound(detail: __('This asset does not exist or was deleted.'), objectName: 'Asset')

  render: =>
    return if !App.Asset.exists(@asset_id)
    asset = App.Asset.find(@asset_id)

    tickets = _.compact(_.map(@linksOf('Ticket'), (link) -> App.Ticket.fullLocal(link.link_object_value)))

    assetGroups = []
    for type, label of { parent: __('Parent assets'), child: __('Child assets'), normal: __('Related assets') }
      assets = _.compact(_.map(_.filter(@linksOf('Asset'), (link) -> link.link_type is type), (link) -> App.Asset.findNative(link.link_object_value)))
      continue if _.isEmpty(assets)
      assetGroups.push { type: type, label: label, assets: _.sortBy(assets, 'name') }

    @html App.view('asset/zoom')(
      asset:        asset
      assetType:    asset.assetType()
      organization: asset.organizationRecord()
      details:      asset.detailAttributes()
      assetGroups:  assetGroups
      tickets:      tickets
      canManage:    @permissionCheck('admin.asset')
    )

    if !_.isEmpty(tickets)
      @$('.js-tickets').html App.view('generic/ticket_list')(
        tickets:  _.sortBy(tickets, (ticket) -> ticket.created_at).reverse()
        object:   'Ticket'
        linkType: 'normal'
        editable: true
        show_id:  true
        show_max: 20
      )

    @renderActions(asset)
    @renderPopovers()

    @taskbarUpdater ||= new App.UpdateTaskbar(genericObject: asset, taskKey: @taskKey)
    App.TaskManager.touch(@taskKey) if @taskKey

  linksOf: (object) =>
    _.filter(@links, (link) -> link.link_object is object)

  renderActions: (asset) =>
    return if !@permissionCheck('admin.asset')

    actions = [
      { name: 'edit',   title: __('Edit'),   callback: @edit }
      { name: 'delete', title: __('Delete'), callback: @destroy }
    ]
    @$('.js-action').html App.view('generic/actions')(items: actions)
    for item in actions
      do (item) =>
        @$(".js-action [data-type=\"#{item.name}\"]").on('click', (e) =>
          e.preventDefault()
          item.callback(asset)
        )

  edit: (asset) =>
    new App.AssetEdit(
      id:        asset.id
      container: @el.closest('.content')
      callback:  @load
    )

  destroy: (asset) =>
    new App.ControllerConfirm(
      message:     __('Do you really want to delete this asset? Its links to tickets and other assets are removed as well.')
      buttonClass: 'btn--danger'
      buttonSubmit: __('Delete')
      container:   @el.closest('.content')
      callback:    =>
        asset.destroy(done: =>
          @navigate '#assets'
          App.TaskManager.remove("Asset-#{asset.id}")
        )
    )

  linkAsset: (e) =>
    e.preventDefault()
    exclude = [@asset_id].concat(_.map(@linksOf('Asset'), (link) -> link.link_object_value))
    new App.AssetLinkModal(
      container:      @el.closest('.content')
      exclude:        exclude
      organizationId: App.Asset.findNative(@asset_id)?.organization_id
      withLinkType:   true
      callback:       (assetId, linkType, done, fail) =>
        App.Asset.link(@asset_id, 'Asset', assetId, linkType, =>
          done()
          @load()
        , fail)
    )

  unlink: (e) =>
    e.preventDefault()
    e.stopPropagation()
    target = $(e.currentTarget)
    App.Asset.unlink(@asset_id, target.data('object'), target.data('object-id'), target.data('link-type'), @load, (message) =>
      @notify(type: 'error', msg: message)
    )

class AssetZoomRouter extends App.ControllerPermanent
  @requiredPermission: ['ticket.agent', 'admin.asset']

  constructor: (params) ->
    super

    App.TaskManager.execute(
      key:        "Asset-#{params.asset_id}"
      controller: 'AssetZoom'
      params:     { asset_id: params.asset_id }
      show:       true
    )

App.Config.set('asset/:asset_id', AssetZoomRouter, 'Routes')
