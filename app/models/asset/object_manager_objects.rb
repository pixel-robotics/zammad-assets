module Asset::ObjectManagerObjects
  def list_objects
    super | ['Asset']
  end

  def list_frontend_objects
    super | ['Asset']
  end
end
