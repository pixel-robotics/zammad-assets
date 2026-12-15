class Asset < ApplicationModel
  include ChecksClientNotification
  include CanSelector
  include CanSearch
  include HasObjectManagerAttributes

  LINKABLE_OBJECTS = %w[Ticket Asset].freeze
  TICKET_FIELD = 'asset'.freeze
  PATH_SEPARATOR = '::'.freeze
  NO_VALUE = 'none'.freeze
  TEXT_FILTER_TYPES = %w[input textarea richtext].freeze
  LIST_FILTER_TYPES = %w[select tree_select boolean active].freeze

  belongs_to :asset_type
  belongs_to :organization, optional: true

  validates :name, presence: true, length: { maximum: 150 }, uniqueness: { scope: :organization_id, case_sensitive: false }
  validate :name_without_path_separator

  after_update :rename_ticket_field_values
  after_destroy :remove_links
  after_commit :sync_ticket_field

  scope :search_sql_extension, lambda { |params|
    filters = (params[:filters] || {}).to_h.with_indifferent_access
    filter_attributes.slice(*filters.keys).reduce(all) do |relation, (name, data_type)|
      relation.filter_by_attribute(name, data_type, filters[name])
    end
  }

  scope :search_sql_query_extension, lambda { |params|
    query = params[:query]&.delete('*')
    return if query.blank?

    columns = filter_attributes.select { |_name, data_type| TEXT_FILTER_TYPES.include?(data_type) }.keys.map { |name| arel_table[name] }
    left_joins(:organization, :asset_type).where_or_cis(
      columns + [Organization.arel_table[:name], AssetType.arel_table[:name]],
      "%#{SqlHelper.quote_like(query.downcase)}%"
    )
  }

  def self.filter_attributes
    ObjectManager::Attribute
      .where(object_lookup_id: ObjectLookup.by_name('Asset'), active: true, to_create: false, to_delete: false)
      .where(data_type: TEXT_FILTER_TYPES + LIST_FILTER_TYPES + ['integer'])
      .pluck(:name, :data_type)
      .to_h
      .select { |name, _data_type| column_names.include?(name) }
  end

  def self.filter_by_attribute(name, data_type, value)
    if TEXT_FILTER_TYPES.include?(data_type)
      where_or_cis([arel_table[name]], "%#{SqlHelper.quote_like(value.to_s.downcase)}%")
    elsif data_type == 'integer'
      value.to_s.match?(%r{\A-?\d+\z}) ? where(name => value.to_i) : none
    else
      where(name => Array.wrap(value).flat_map { |item| item == NO_VALUE ? [nil, ''] : [item] })
    end
  end

  def self.filter_facets
    filter_attributes.select { |_name, data_type| LIST_FILTER_TYPES.include?(data_type) }.to_h do |name, _data_type|
      [name, distinct.pluck(name).map { |value| value.nil? || value == '' ? NO_VALUE : value.to_s }.uniq]
    end
  end

  def self.search_default_sort_by
    'name'
  end

  def self.search_default_order_by
    'asc'
  end

  def self.ticket_field_options
    by_organization = where(active: true).includes(:organization).sort_by { |asset| asset.name.downcase }.group_by(&:organization)
    organizations = by_organization.keys.compact.sort_by { |organization| organization.name.downcase }
    options = organizations.map do |organization|
      { 'name' => organization.name, 'value' => organization.name, 'disabled' => true,
        'children' => by_organization[organization].map { |asset| { 'name' => asset.name, 'value' => asset.ticket_field_value } } }
    end
    options + Array(by_organization[nil]).map { |asset| { 'name' => asset.name, 'value' => asset.ticket_field_value } }
  end

  def self.sync_ticket_field
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: TICKET_FIELD)
    return if !attribute

    options = ticket_field_options
    return if attribute.data_option[:options] == options

    historical = (attribute.data_option[:historical_options] || {})
      .merge(ObjectManager::Attribute.data_options_hash(attribute.data_option[:options]))
      .merge(ObjectManager::Attribute.data_options_hash(options))
    attribute.update!(data_option: attribute.data_option.merge(options: options, historical_options: historical))
  end

  def self.from_ticket_field(value)
    return if value.blank?

    organization_name, name = value.include?(PATH_SEPARATOR) ? value.split(PATH_SEPARATOR, 2) : [nil, value]
    organization = organization_name && Organization.find_by(name: organization_name)
    return if organization_name && !organization

    find_by(organization: organization, name: name)
  end

  def self.link_ticket_field(ticket, previous_value, value)
    previous = from_ticket_field(previous_value)
    current  = from_ticket_field(value)
    return if previous == current

    Link.remove(ticket_link(ticket, previous)) if previous
    Link.add(ticket_link(ticket, current)) if current
  end

  def self.ticket_link(ticket, asset)
    { link_type: 'normal', link_object_source: 'Ticket', link_object_source_value: ticket.id,
      link_object_target: 'Asset', link_object_target_value: asset.id }
  end

  def ticket_field_value
    organization ? [organization.name, name].join(PATH_SEPARATOR) : name
  end

  def assets(data = {})
    data = super
    data = asset_type.assets(data) if asset_type
    data = organization.assets(data) if organization
    data
  end

  def links(user)
    Link.list(link_object: 'Asset', link_object_value: id, user: user)
      .select { |item| LINKABLE_OBJECTS.include?(item['link_object']) }
  end

  private

  def name_without_path_separator
    return if !name&.include?(PATH_SEPARATOR)

    errors.add(:name, "must not contain '#{PATH_SEPARATOR}'")
  end

  def rename_ticket_field_values
    return if !saved_change_to_name? && !saved_change_to_organization_id?
    return if !Ticket.column_names.include?(TICKET_FIELD)

    previous_organization = Organization.find_by(id: organization_id_before_last_save)
    previous_value = previous_organization ? [previous_organization.name, name_before_last_save].join(PATH_SEPARATOR) : name_before_last_save
    Ticket.where(TICKET_FIELD => previous_value).update_all(TICKET_FIELD => ticket_field_value)
  end

  def remove_links
    Link.remove_all(link_object: 'Asset', link_object_value: id)
  end

  def sync_ticket_field
    self.class.sync_ticket_field
  end
end
