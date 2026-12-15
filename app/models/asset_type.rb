class AssetType < ApplicationModel
  include ChecksClientNotification
  include CanSelector
  include CanSearch

  serialize :field_names, coder: JSON, type: Array

  validates :name, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 150 }
  validates :note, length: { maximum: 250 }

  before_destroy :ensure_unused

  def self.search_default_sort_by
    'name'
  end

  def self.search_default_order_by
    'asc'
  end

  def field_names=(value)
    super(Array(value).map(&:to_s).compact_blank.uniq)
  end

  private

  def ensure_unused
    return if !Asset.exists?(asset_type_id: id)

    raise Exceptions::UnprocessableEntity, __('This asset type is still used by assets.')
  end
end
