class AssetsController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  LINK_TYPES = %w[normal parent child].freeze

  def index
    model_index_render(Asset, params)
  end

  def show
    model_show_render(Asset, params)
  end

  def search
    model_search_render(Asset, params)
  end

  def facets
    render json: Asset.filter_facets
  end

  def attributes
    elements = ObjectManager::Object.new('Asset').attributes(current_user, nil, data_only: false)

    render json: elements.map { |element| attribute_json(element) }
  end

  def default_columns
    columns = Array(params[:columns]).map(&:to_s) & (Asset.column_names + ['updated_at'])
    raise Exceptions::UnprocessableEntity, __('At least one column is required.') if columns.empty?

    Setting.set('asset_default_columns', columns)
    render json: { columns: columns }
  end

  def create
    model_create_render(Asset, params)
  end

  def update
    model_update_render(Asset, params)
  end

  def destroy
    model_destroy_render(Asset, params)
  end

  def links
    asset = Asset.find(params[:id])
    items = asset.links(current_user)

    render json: {
      links:  items,
      assets: Link.reduce_assets(asset.assets({}), items),
    }
  end

  def link_add
    asset  = Asset.find(params[:id])
    target = link_target(asset)

    link = Link.add(
      link_type:                link_type,
      link_object_source:       params[:link_object],
      link_object_source_value: target.id,
      link_object_target:       'Asset',
      link_object_target_value: asset.id,
    )

    if link.persisted?
      render json: link, status: :created
    else
      render json: { error: link.errors.full_messages.first }, status: :unprocessable_content
    end
  end

  def link_remove
    asset  = Asset.find(params[:id])
    target = link_target(asset)

    Link.remove(
      link_type:                link_type,
      link_object_source:       params[:link_object],
      link_object_source_value: target.id,
      link_object_target:       'Asset',
      link_object_target_value: asset.id,
    )

    render json: {}, status: :ok
  end

  private

  def attribute_json(element)
    attribute = element.attribute

    {
      name:        attribute.name,
      display:     attribute.display,
      data_type:   attribute.data_type,
      data_option: attribute.public_data_option,
      screens:     element.screens,
      position:    attribute.position,
    }
  end

  def model_search_params(params)
    super.merge(filters: params.to_unsafe_h.slice(*Asset.filter_attributes.keys).compact_blank)
  end

  def link_type
    return 'normal' if params[:link_object] == 'Ticket'

    type = params[:link_type].presence || 'normal'
    raise Exceptions::UnprocessableEntity, __('Unknown link type.') if LINK_TYPES.exclude?(type)

    type
  end

  def link_target(asset)
    case params[:link_object]
    when 'Ticket'
      ticket = Ticket.find(params[:link_object_value])
      authorize!(ticket, :agent_update_access?)
      ticket
    when 'Asset'
      authorize!(asset, :update?)
      Asset.find(params[:link_object_value])
    else
      raise Exceptions::UnprocessableEntity, __('Assets can only be linked to tickets and assets.')
    end
  end
end
