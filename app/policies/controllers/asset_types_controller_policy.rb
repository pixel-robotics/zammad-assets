class Controllers::AssetTypesControllerPolicy < Controllers::ApplicationControllerPolicy
  default_permit! ['admin.asset']

  permit! %i[index show search], to: ['ticket.agent', 'admin.asset']
end
