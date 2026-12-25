# frozen_string_literal: true

module RobotLab
  module ACP
    # An ACP agent that answers prompts with a robot or a network.
    class Agent < SimpleAcp::Agent
      # Pass either a robot or network, or a block that builds one.
      #
      # The block runs once per conversation and receives the ACP session
      # (+session.cwd+ is the editor's project folder). Prefer it: every
      # conversation gets its own robot, so conversations run side by side
      # and share nothing.
      #
      # A robot or network passed directly serves every conversation. Each one
      # keeps its own message history, but they take turns, and they share the
      # robot's memory.
      #
      # @param runnable [RobotLab::Runnable, nil]
      # @param name [String, nil] defaults to the runnable's name
      # @param version [String]
      # @param title [String, nil] name for people to read
      # @param accepts [Array<Symbol>] :image and :audio, if the model takes them
      # @yieldparam session [SimpleAcp::Agent::Session]
      # @yieldreturn [RobotLab::Runnable]
      # :reek:ControlParameter -- `name ||` is a default, not a mode.
      def initialize(runnable = nil, name: nil, version: '0.0.0', title: nil, accepts: [], &factory)
        raise ArgumentError, 'pass a robot or network, or a block that builds one' unless runnable.nil? ^ factory.nil?

        check(runnable) if runnable
        super(name: name || runnable&.name || 'robot_lab', version: version, title: title)
        @shared  = Conversation::Shared.new(runnable) if runnable
        @factory = factory
        accepts(:embedded_context, *accepts)
        capabilities(mcp_capabilities: { http: true })
      end

      # Handles session/new.
      # :reek:FeatureEnvy -- a handler works on the session it is given.
      def new_session(session)
        session.data[:conversation] = @shared ? @shared.conversation : Conversation.new(check(@factory.call(session)))
        nil
      end

      # Handles session/prompt.
      def prompt(turn) = conversation(turn.session).answer(turn)

      # Handles session/close.
      def close_session(session)
        conversation(session).close
        nil
      end

      private

      def conversation(session) = session.data.fetch(:conversation)

      # :reek:FeatureEnvy -- checks its argument.
      def check(runnable)
        return runnable if runnable.is_a?(RobotLab::Runnable)

        raise ArgumentError, "expected a RobotLab robot or network, got #{runnable.class}"
      end
    end
  end
end
