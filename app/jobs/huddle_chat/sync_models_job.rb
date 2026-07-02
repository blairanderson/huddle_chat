module HuddleChat
  # Refreshes the local OpenRouter model catalog. Seed on install; refresh
  # daily via the host's recurring scheduler (documented, optional).
  class SyncModelsJob < ApplicationJob
    queue_as :default

    def perform
      seen = []

      OpenRouter::Client.new.models.each do |m|
        slug = m["id"]
        next if slug.blank?

        pricing = m["pricing"] || {}
        record  = Model.find_or_initialize_by(slug: slug)
        record.assign_attributes(
          name:                    m["name"],
          context_length:          m["context_length"],
          prompt_price_micros:     price_to_micros(pricing["prompt"]),
          completion_price_micros: price_to_micros(pricing["completion"]),
          active:                  true,
          synced_at:               Time.current
        )
        record.save!
        seen << slug
      end

      # Deactivate models no longer offered (keep rows for historical usage).
      Model.where.not(slug: seen).update_all(active: false) if seen.any?
    end

    private

    def price_to_micros(value)
      return nil if value.nil?
      (value.to_f * 1_000_000).round
    end
  end
end
