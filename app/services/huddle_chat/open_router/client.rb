require "faraday"
require "json"

module HuddleChat
  module OpenRouter
    # Thin wrapper over OpenRouter's OpenAI-compatible API. Handles the single
    # shared server key, attribution headers, SSE parsing for streaming, and a
    # plain (non-streaming) completion used for autotitling.
    class Client
      BASE_URL = "https://openrouter.ai/api/v1".freeze

      Usage = Struct.new(:prompt_tokens, :completion_tokens, :cost, keyword_init: true) do
        def self.zero
          new(prompt_tokens: 0, completion_tokens: 0, cost: 0.0)
        end
      end

      # What a streamed completion produced besides the yielded deltas:
      # token/cost usage plus any annotations (e.g. url_citation entries from
      # the openrouter:web_search server tool).
      Result = Struct.new(:usage, :annotations, keyword_init: true)

      def initialize(api_key: HuddleChat.openrouter_api_key,
                     app_name: HuddleChat.app_name,
                     app_url: HuddleChat.app_url)
        @api_key  = api_key
        @app_name = app_name
        @app_url  = app_url
      end

      # Streams a chat completion. Yields content deltas as they arrive and
      # returns a Result (usage + annotations; zeros/empty if the provider
      # reported none).
      #
      # tools: OpenRouter tool definitions (e.g. server tools such as
      #   { type: "openrouter:web_search" }) attached to the request.
      # extra: arbitrary params merged into the request body — full access to
      #   the OpenRouter API surface (reasoning, provider routing, plugins…).
      #   Core keys (model, messages, stream) always win.
      def stream_chat(messages:, model:, user: nil, tools: nil, extra: nil, &block)
        result = Result.new(usage: Usage.zero, annotations: [])
        buffer = +""
        raw    = +""

        body = {}
        body.merge!(extra.deep_symbolize_keys) if extra.present?
        body[:tools] = tools if tools.present?
        body[:user]  = user  if user
        body[:usage] ||= { include: true }
        body.merge!(model: model, messages: messages, stream: true)

        response = connection.post("chat/completions") do |req|
          apply_headers(req)
          req.body = JSON.generate(body)
          req.options.on_data = proc do |chunk, _received|
            raw << chunk
            buffer << chunk
            consume_events(buffer, result, &block)
          end
        end

        raise error_for(response.status, raw) unless response.success?
        result
      end

      # Non-streaming completion — returns the full assistant text.
      def chat(messages:, model:)
        resp = connection.post("chat/completions") do |req|
          apply_headers(req)
          req.body = JSON.generate(model: model, messages: messages, stream: false)
        end
        raise error_for(resp.status, resp.body) unless resp.success?
        JSON.parse(resp.body).dig("choices", 0, "message", "content")
      end

      # Returns the raw model list (array of hashes) from GET /models.
      def models
        resp = connection.get("models") { |req| apply_headers(req) }
        raise error_for(resp.status, resp.body) unless resp.success?
        JSON.parse(resp.body).fetch("data", [])
      end

      private

      def connection
        @connection ||= Faraday.new(url: BASE_URL)
      end

      def apply_headers(req)
        req.headers["Authorization"] = "Bearer #{@api_key}"
        req.headers["Content-Type"]  = "application/json"
        req.headers["HTTP-Referer"]  = @app_url  if @app_url
        req.headers["X-Title"]       = @app_name if @app_name
      end

      # Consumes every complete `\n\n`-terminated SSE event from the buffer,
      # yielding content deltas and folding usage + annotations in. Leaves any
      # trailing partial event in the buffer for the next chunk.
      def consume_events(buffer, result)
        while (idx = buffer.index("\n\n"))
          event = buffer.slice!(0, idx + 2)
          event.each_line do |line|
            line = line.strip
            next unless line.start_with?("data:")

            data = line.sub(/\Adata:\s*/, "")
            next if data.empty?
            return if data == "[DONE]"

            json = parse_json(data)
            next unless json

            if (delta = json.dig("choices", 0, "delta", "content"))
              yield delta if block_given?
            end
            fold_annotations(result.annotations, json.dig("choices", 0, "delta", "annotations"))
            fold_usage(result.usage, json["usage"])
          end
        end
      end

      # Accumulates annotations (url_citation entries from web search),
      # deduping by URL since providers may repeat them across deltas.
      def fold_annotations(annotations, reported)
        return unless reported.is_a?(Array)
        reported.each do |annotation|
          key = annotation.dig("url_citation", "url") || annotation
          next if annotations.any? { |a| (a.dig("url_citation", "url") || a) == key }
          annotations << annotation
        end
      end

      def fold_usage(usage, reported)
        return unless reported
        usage.prompt_tokens     = reported["prompt_tokens"]     if reported["prompt_tokens"]
        usage.completion_tokens = reported["completion_tokens"] if reported["completion_tokens"]
        usage.cost              = reported["cost"]              if reported["cost"]
      end

      def parse_json(str)
        JSON.parse(str)
      rescue JSON::ParserError
        nil
      end

      # Builds a typed error from a failed response, pulling OpenRouter's
      # `{ "error": { "message": ... } }` body when present.
      def error_for(status, body)
        detail = parse_json(body.to_s)&.dig("error", "message")
        message =
          case status
          when 401, 403 then "OpenRouter rejected the API key (#{status})."
          when 429      then "OpenRouter rate limit reached (429)."
          else               "OpenRouter request failed (#{status})."
          end
        message = "#{message} #{detail}".strip if detail
        Error.new(status, message)
      end
    end
  end
end
