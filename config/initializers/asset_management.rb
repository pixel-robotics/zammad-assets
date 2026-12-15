Rails.application.config.to_prepare do
  ObjectManager.singleton_class.prepend(Asset::ObjectManagerObjects)
end
