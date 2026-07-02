module HuddleChat
  class Message < ApplicationRecord
    include HuddleChat::Ownable

    ROLES = %w[user assistant system].freeze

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
