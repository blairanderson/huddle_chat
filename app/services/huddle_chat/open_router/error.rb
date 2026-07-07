module HuddleChat
  module OpenRouter
    # Raised for any non-2xx OpenRouter response (bad/missing key, rate limit,
    # provider outage). Carries the HTTP status and a human-readable message so
    # transports can persist it to Message#error and show the developer/user a
    # real cause instead of a silent empty reply.
    class Error < StandardError
      attr_reader :status

      def initialize(status, message)
        @status = status
        super(message)
      end
    end
  end
end
