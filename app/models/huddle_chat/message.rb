module HuddleChat
  class Message < ApplicationRecord
    include HuddleChat::Ownable

    ROLES = %w[user assistant system].freeze

    # OpenRouter annotations (url_citation entries from web search) as a raw
    # JSON array. Positional coder syntax was removed in Rails 7.2; the
    # keyword form arrived in 7.1 — support both for Rails 6.1 hosts.
    if ActiveRecord.gem_version >= Gem::Version.new("7.1")
      serialize :annotations, coder: JSON
    else
      serialize :annotations, JSON
    end

    belongs_to :conversation

    validates :role, inclusion: { in: ROLES }

    scope :assistant_messages, -> { where(role: "assistant") }

    def completed?
      completed_at.present?
    end

    def cancelled?
      cancelled_at.present?
    end

    # Aggregate token + cost totals for the current relation, used by the
    # admin usage dashboard (call on a scoped relation, e.g.
    # `Message.owned_by(id).usage_totals`).
    def self.usage_totals
      {
        prompt_tokens:     sum(:prompt_tokens),
        completion_tokens: sum(:completion_tokens),
        cost_micros:       sum(:cost_micros),
        count:             count
      }
    end
  end
end
