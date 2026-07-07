module HuddleChat
  # Cached OpenRouter model catalog (synced by SyncModelsJob). The models
  # API endpoint keeps it fresh lazily: an empty catalog syncs inline, a
  # stale one refreshes in the background.
  class Model < ApplicationRecord
    SYNC_TTL = 24.hours

    validates :slug, presence: true, uniqueness: true

    scope :active, -> { where(active: true) }

    # True when the catalog has never synced (or not within the TTL).
    def self.stale?
      last = active.maximum(:synced_at)
      last.nil? || last < SYNC_TTL.ago
    end

    # Respects the host's `available_models` allowlist (nil => allow all).
    def self.allowed
      list = HuddleChat.available_models
      list.present? ? where(slug: list) : all
    end
  end
end
