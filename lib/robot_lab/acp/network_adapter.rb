# frozen_string_literal: true

module RobotLab
  module ACP
    # Wraps a RobotLab::Network as an ACP agent handler.
    #
    # Only :none interactive mode is supported for v1 — interactive flows
    # require per-robot queue injection across all network robots, which is
    # planned for a future release.
    class NetworkAdapter
      def initialize(network, interactive: :none)
        if interactive != :none
          raise ArgumentError,
                "NetworkAdapter only supports interactive: :none in v1. " \
                "For interactive network flows, wrap individual robots with RobotAdapter."
        end

        @network = network
      end

      def call(context)
        input_text = context.input.map(&:text_content).join("\n")
        reply      = @network.run(message: input_text).last_text_content
        SimpleAcp::Models::Message.agent(reply.to_s)
      end
    end
  end
end
