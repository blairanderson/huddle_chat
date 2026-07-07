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
        next unless text_chat_model?(m)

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

    # HuddleChat is a text chat: the composer sends text and the thread
    # renders text. Keep only models that accept text in and produce text out,
    # excluding TTS/audio and image-generation models the UI can't use.
    # Vision models (text+image->text) still qualify — they take text prompts.
    def text_chat_model?(m)
      arch    = m["architecture"] || {}
      inputs  = arch["input_modalities"]
      outputs = arch["output_modalities"]

      if inputs.is_a?(Array) && outputs.is_a?(Array)
        inputs.include?("text") && outputs.include?("text")
      else
        # Legacy shape: a "modality" string like "text+image->text".
        input, _, output = (arch["modality"] || "text->text").partition("->")
        input.include?("text") && output.include?("text")
      end
    end

    def price_to_micros(value)
      return nil if value.nil?
      (value.to_f * 1_000_000).round
    end
  end
end
