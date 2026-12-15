class AssetPolicy < ApplicationPolicy
  def show?
    user.permissions?(['ticket.agent', 'admin.asset'])
  end

  def update?
    user.permissions?('admin.asset')
  end
end
