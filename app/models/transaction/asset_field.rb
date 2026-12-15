class Transaction::AssetField
  def initialize(item, params = {})
    @item = item
    @params = params
  end

  def perform
    return if Setting.get('import_mode')
    return if @item[:object] != 'Ticket'

    ticket = Ticket.find_by(id: @item[:object_id])
    return if !ticket || !ticket.has_attribute?(Asset::TICKET_FIELD)

    previous_value, value = changes || [nil, ticket[Asset::TICKET_FIELD]]
    Asset.link_ticket_field(ticket, previous_value, value)
  end

  private

  def changes
    return if @item[:type] != 'update'

    @item[:changes]&.dig(Asset::TICKET_FIELD) || [nil, nil]
  end
end
