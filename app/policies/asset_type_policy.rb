class AssetTypePolicy < ApplicationPolicy
  def show?
    user.permissions?(['ticket.agent', 'admin.asset'])
  end
end
