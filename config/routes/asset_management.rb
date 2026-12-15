Zammad::Application.routes.draw do
  api_path = Rails.configuration.api_path

  match api_path + '/asset_types',        to: 'asset_types#index',   via: :get
  match api_path + '/asset_types/search', to: 'asset_types#search',  via: %i[get post]
  match api_path + '/asset_types/:id',    to: 'asset_types#show',    via: :get
  match api_path + '/asset_types',        to: 'asset_types#create',  via: :post
  match api_path + '/asset_types/:id',    to: 'asset_types#update',  via: :put
  match api_path + '/asset_types/:id',    to: 'asset_types#destroy', via: :delete

  match api_path + '/assets',             to: 'assets#index',        via: :get
  match api_path + '/assets/search',      to: 'assets#search',       via: %i[get post]
  match api_path + '/assets/facets',      to: 'assets#facets',       via: :get
  match api_path + '/assets/default_columns', to: 'assets#default_columns', via: :put
  match api_path + '/assets/attributes',  to: 'assets#attributes',   via: :get
  match api_path + '/assets/:id',         to: 'assets#show',         via: :get
  match api_path + '/assets',             to: 'assets#create',       via: :post
  match api_path + '/assets/:id',         to: 'assets#update',       via: :put
  match api_path + '/assets/:id',         to: 'assets#destroy',      via: :delete
  match api_path + '/assets/:id/links',   to: 'assets#links',        via: :get
  match api_path + '/assets/:id/links',   to: 'assets#link_add',     via: :post
  match api_path + '/assets/:id/links',   to: 'assets#link_remove',  via: :delete
end
