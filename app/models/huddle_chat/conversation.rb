module HuddleChat
  class Conversation < ApplicationRecord
    include HuddleChat::Ownable

    has_many :messages, -> { order(:created_at) }, dependent: :destroy

    scope :published, -> { where.not(published_at: nil) }
    scope :library_for, ->(resource) {
      next none if resource.nil?
      published.in_resource(resource.class.polymorphic_name, resource.id)
    }

    def published?
      published_at.present?
    end

    # Readable by its creator, or by anyone in the same workspace once shared.
    def readable_by?(user:, resource:)
      user_id == user&.id || (published? && same_resource?(resource))
    end

    def same_resource?(resource)
      resource.present? &&
        resource_type == resource.class.polymorphic_name &&
        resource_id == resource.id
    end
  end
end
