module HuddleChat
  # Cached OpenRouter model catalog (synced by SyncModelsJob).
  class Model < ApplicationRecord
    validates :slug, presence: true, uniqueness: true

    scope :active, -> { where(active: true) }

    # Respects the host's `available_models` allowlist (nil => allow all).
    def self.allowed
      list = HuddleChat.available_models
      list.present? ? where(slug: list) : all
    end
  end
end
