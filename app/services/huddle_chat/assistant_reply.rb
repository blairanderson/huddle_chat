module HuddleChat
  # The single place that talks to OpenRouter and owns persistence. Every
  # transport (SSE, cable, JSON) calls #call with a sink block; this class
  # never knows how tokens are delivered. It persists the assistant Message +
  # usage on completion, updates the conversation, and enqueues autotitling.
  class AssistantReply
    # Errors that mean "the consumer went away" — persist the partial + cancel.
    def self.cancellation_errors
      errors = [ HuddleChat::StreamCancelled, IOError ]
      if defined?(ActionController::Live::ClientDisconnected)
        errors << ActionController::Live::ClientDisconnected
      end
      errors
    end

    # web_search: per-message override of the config default — true forces the
    # web search tool on, false off, nil defers to HuddleChat.web_search.
    def initialize(conversation:, model:, user: nil, client: nil, cancelled_by: nil, web_search: nil)
      @conversation = conversation
      @model        = model
      @user         = user
      @client       = client || OpenRouter::Client.new
      @cancelled_by = cancelled_by
      @web_search   = web_search
    end

    # Streams the reply, yielding deltas to the transport sink. Returns the
    # persisted HuddleChat::Message (completed, or cancelled with a partial).
    def call
      content   = +""
      cancelled = false
      error     = nil
      result    = nil

      begin
        result = @client.stream_chat(
          messages: history, model: @model, user: user_attribution,
          tools: server_tools.presence, extra: HuddleChat.request_options.presence
        ) do |delta|
          content << delta
          yield delta if block_given?
        end
      rescue *self.class.cancellation_errors
        cancelled = true
      rescue => e
        # Provider/network failure (bad key, rate limit, outage). Persist a
        # real cause instead of a silent empty reply.
        error = e.message
      end

      persist(content, result, cancelled: cancelled, error: error)
    end

    private

    # OpenRouter server tools attached to the request, per config + the
    # per-message web_search override. Empty array => no tools key sent.
    def server_tools
      tools = []
      if HuddleChat.web_search && @web_search != false
        tools << tool("openrouter:web_search", HuddleChat.web_search_options)
      end
      tools << tool("openrouter:fusion", HuddleChat.fusion_options) if HuddleChat.fusion
      tools
    end

    def tool(type, options)
      definition = { type: type }
      definition[:parameters] = options if options.present?
      definition
    end

    def persist(content, result, cancelled:, error:)
      usage = result&.usage
      now = Time.current
      message = @conversation.messages.create!(
        role:              "assistant",
        content:           content,
        resource_type:     @conversation.resource_type,
        resource_id:       @conversation.resource_id,
        model_slug:        @model,
        prompt_tokens:     usage&.prompt_tokens.to_i,
        completion_tokens: usage&.completion_tokens.to_i,
        cost_micros:       cost_micros(usage),
        annotations:       result&.annotations.presence,
        completed_at:      (now if !cancelled && error.nil?),
        cancelled_at:      (now if cancelled),
        cancelled_by:      (@cancelled_by if cancelled),
        error:             error
      )
      @conversation.update!(last_message_at: now)
      maybe_autotitle unless error
      message
    end

    def cost_micros(usage)
      return 0 unless usage&.cost
      (usage.cost.to_f * 1_000_000).round
    end

    def history
      @conversation.messages.map { |m| { role: m.role, content: m.content } }
    end

    # Stable, non-reversible per-user token for OpenRouter-side segmentation —
    # never leaks the host's raw user id.
    def user_attribution
      return nil unless @user
      require "digest"
      Digest::SHA256.hexdigest("huddle_chat:#{@user.id}")[0, 32]
    end

    def maybe_autotitle
      return if @conversation.title.present?
      HuddleChat::AutotitleConversationJob.perform_later(@conversation)
    end
  end
end
