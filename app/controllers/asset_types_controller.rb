class AssetTypesController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  def index
    model_index_render(AssetType, params)
  end

  def show
    model_show_render(AssetType, params)
  end

  def search
    model_search_render(AssetType, params)
  end

  def create
    model_create_render(AssetType, params)
  end

  def update
    model_update_render(AssetType, params)
  end

  def destroy
    model_destroy_render(AssetType, params)
  end
end
