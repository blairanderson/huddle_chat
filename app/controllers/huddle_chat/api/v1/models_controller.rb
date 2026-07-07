module HuddleChat
  module Api
    module V1
      # Model catalog for the picker (respects the available_models allowlist).
      class ModelsController < BaseController
        def index
          refresh_catalog
          models = Model.allowed.active.order(:name)
          render json: models.map { |m| model_json(m) }
        end

        private

        # Self-populating cache of GET openrouter.ai/api/v1/models: an empty
        # catalog syncs inline (the first request pays one OpenRouter round
        # trip), a stale one refreshes in the background while this request
        # serves the cached list. Sync failures degrade to whatever is cached —
        # the picker falls back to the default model.
        def refresh_catalog
          if Model.active.none?
            SyncModelsJob.perform_now
          elsif Model.stale?
            SyncModelsJob.perform_later
          end
        rescue => e
          Rails.logger.warn("[HuddleChat] model catalog sync failed: #{e.message}")
        end
      end
    end
  end
end
