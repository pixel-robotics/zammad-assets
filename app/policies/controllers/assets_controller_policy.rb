class Controllers::AssetsControllerPolicy < Controllers::ApplicationControllerPolicy
  default_permit! ['admin.asset']

  permit! %i[index show search facets attributes links link_add link_remove], to: ['ticket.agent', 'admin.asset']
end
