module HuddleChat
  module Api
    module V1
      # Admin-gated usage analytics: per-user and per-model token + cost
      # rollups derived from Message aggregates. Optionally scoped to the
      # current workspace with ?scope=team.
      class UsagesController < BaseController
        before_action :require_admin

        def show
          scope = Message.all
          if params[:scope] == "team" && current_huddle_resource
            scope = scope.in_resource(
              current_huddle_resource.class.polymorphic_name,
              current_huddle_resource.id
            )
          end

          render json: {
            totals:   scope.usage_totals,
            by_user:  by_user(scope),
            by_model: by_model(scope)
          }
        end

        private

        def require_admin
          head :forbidden unless HuddleChat.authorize_admin.call(current_huddle_user)
        end

        def by_user(scope)
          rows = aggregate(scope, :user_id)
          names = user_names(rows.map { |r| r[:key] })
          rows.map { |r| r.merge(user_id: r[:key], user_name: names[r[:key]]).except(:key) }
        end

        def by_model(scope)
          aggregate(scope, :model_slug).map { |r| r.merge(model_slug: r[:key]).except(:key) }
        end

        def aggregate(scope, column)
          scope.group(column).pluck(
            column,
            Arel.sql("COALESCE(SUM(prompt_tokens), 0)"),
            Arel.sql("COALESCE(SUM(completion_tokens), 0)"),
            Arel.sql("COALESCE(SUM(cost_micros), 0)"),
            Arel.sql("COUNT(*)")
          ).map do |key, prompt, completion, cost, count|
            { key: key, prompt_tokens: prompt, completion_tokens: completion, cost_micros: cost, count: count }
          end
        end

        def user_names(ids)
          klass = HuddleChat.user_class
          return {} unless klass
          klass.where(id: ids.compact).index_by(&:id).transform_values { |u| u.public_send(HuddleChat.user_name) }
        end
      end
    end
  end
end
