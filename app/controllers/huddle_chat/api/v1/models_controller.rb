module HuddleChat
  module Api
    module V1
      # Model catalog for the picker (respects the available_models allowlist).
      class ModelsController < BaseController
        def index
          models = Model.allowed.active.order(:name)
          render json: models.map { |m| model_json(m) }
        end
      end
    end
  end
end
