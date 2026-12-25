# frozen_string_literal: true

module RobotLab
  module ACP
    # One prompt being answered by a robot or a network.
    class Run
      # How a model's finish reason is called in ACP.
      STOP_REASONS = { max_tokens: :max_tokens, content_filter: :refusal }.freeze

      # A robot that keeps calling tools past its limit.
      ROUND_LIMITS = [RobotLab::ToolLoopError, RubyLLM::ToolRoundLimitError].freeze

      # @param conversation [Conversation]
      # @param turn [SimpleAcp::Agent::Turn]
      def initialize(conversation, turn)
        @turn      = turn
        @runnable  = conversation.runnable
        @tools     = ToolCalls.new(turn, always_allowed: conversation.always_allowed)
        @questions = Questions.new(turn)
        @plan      = NetworkPlan.new(turn, @runnable) if @runnable.network?
        @lock      = Mutex.new
        @running   = []
        @streamed  = false
      end

      # @return [Symbol, nil] the stop reason, nil for a normal end
      # :reek:TooManyStatements -- run, finish, and one line for each way to fail.
      def call
        stop_if_cancelled!
        result = with_user { @runnable.network? ? run_network : run_robot }
        finish(result)
      rescue *ROUND_LIMITS
        :max_turn_requests
      rescue SimpleAcp::Error, RubyLLM::CancelledError
        raise
      rescue StandardError => e
        raise failure(e)
      end

      # Stops the robots that are running. From any thread.
      def cancel = @lock.synchronize { @running.each { |robot| robot.chat.cancel } }

      # Called by {RunHook} around each robot's run.
      def around_robot(context, &)
        robot = context.robot
        clear_cancel(robot)
        @lock.synchronize { @running << robot }
        stop_if_cancelled!
        @plan ? @plan.around(context.task, &) : yield
      ensure
        @lock.synchronize { @running.delete(robot) }
      end

      # Called by {RunHook} around each tool call. AskUser is answered here, so
      # it never reaches for a terminal.
      def around_tool(context, &)
        stop_if_cancelled!
        return @tools.around(context, &) unless context.tool.is_a?(RobotLab::AskUser)

        context.tool_result = @questions.ask_user(context.tool_args)
      rescue SimpleAcp::Cancelled
        raise RubyLLM::CancelledError
      end

      private

      def run_robot
        @runnable.run(prompt.text, mcp: McpServers.for_run(@runnable, @turn.session), **options) { |chunk| stream(chunk) }
      end

      def run_network = @runnable.run(prompt.text, mcp: :inherit, **options).value

      def prompt = @prompt ||= PromptContent.new(@turn.prompt)

      def options
        attachments = prompt.attachments
        { tools: :inherit, hooks: [RunHook.for(self)], **(attachments.any? ? { with: attachments } : {}) }
      end

      def stream(chunk)
        return if @turn.cancelled? # the chat stops itself at the next chunk

        thought = chunk.thinking&.text
        content = chunk.content
        @turn.think(thought) if present?(thought)
        say(content)         if present?(content)
      rescue SimpleAcp::Cancelled
        nil
      end

      def say(text)
        @streamed = true
        @turn.say(text)
      end

      def present?(text) = text.is_a?(String) && !text.empty?

      # A model that does not stream, and every network, has said nothing yet.
      def finish(result)
        stop_if_cancelled!
        reply = result.last_text_content
        say(reply) if !@streamed && present?(reply)
        STOP_REASONS[result.stop_reason&.to_sym]
      end

      # Lets the user decide on tool calls and answer questions while the
      # block runs. A robot built with handlers of its own keeps them.
      def with_user
        saved = @runnable.crew.uniq.map { |robot| [robot, connect(robot)] }
        yield
      ensure
        saved&.each { |robot, handlers| disconnect(robot, handlers) }
      end

      # Core takes these handlers only when a robot is built, and a network
      # has no other way to pass them on.
      def connect(robot)
        config   = robot.config
        handlers = {}
        handlers[:@on_input_request] = @questions.method(:answer) unless config.on_input_request
        unless config.on_tool_approval || config.tool_approval == :approve
          handlers[:@on_tool_approval] = @tools.method(:approve?)
        end
        handlers.to_h { |name, handler| [name, replace(robot, name, handler)] }
      end

      def disconnect(robot, handlers)
        handlers.each { |name, handler| replace(robot, name, handler) }
        robot.chat.close_unfinished_tool_calls # or the next prompt is refused, after a failure or a kill
      end

      def replace(robot, name, handler)
        robot.instance_variable_get(name).tap { robot.instance_variable_set(name, handler) }
      end

      # A cancel that came just as a run ended would stop the next one.
      # Asking a cancelled chat to go on clears the mark and does nothing else.
      def clear_cancel(robot)
        chat = robot.chat
        chat.generate if chat.cancelled?
      rescue RubyLLM::CancelledError
        nil
      end

      def stop_if_cancelled! = (raise RubyLLM::CancelledError if @turn.cancelled?)

      # The user is the one running this program, so tell them what went wrong.
      def failure(error)
        RobotLab.config.logger.error("ACP: '#{@runnable.name}' failed: #{error.full_message(highlight: false)}")
        SimpleAcp::InternalError.new("#{@runnable.name} failed: #{error.message}")
      end
    end
  end
end
