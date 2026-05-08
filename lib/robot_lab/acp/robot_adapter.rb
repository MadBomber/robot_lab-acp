# frozen_string_literal: true

module RobotLab
  module ACP
    # Wraps a RobotLab::Robot as an ACP agent handler.
    #
    # Pass the adapter's #call method as the agent block:
    #
    #   adapter = RobotAdapter.new(robot, interactive: :acp_tool)
    #   acp_server.agent(robot.name, description: robot.description) do |ctx|
    #     adapter.call(ctx)
    #   end
    #
    # interactive modes:
    #   :none      — robot runs sync; AskUser blocks stdin (raises helpfully)
    #   :acp_tool  — ACP::AskUserTool replaces AskUser; Thread+Queue bridge
    #   :io_bridge — IoBridge replaces robot.input/output; Thread+Queue bridge
    class RobotAdapter
      VALID_MODES = %i[none acp_tool io_bridge].freeze

      def initialize(robot, interactive: :none, answer_timeout: nil)
        unless VALID_MODES.include?(interactive)
          raise ArgumentError, "interactive must be one of #{VALID_MODES.inspect}"
        end

        @robot          = robot
        @interactive    = interactive
        @answer_timeout = answer_timeout
      end

      def call(context)
        input_text = context.input.map(&:text_content).join("\n")

        case @interactive
        when :none
          run_simple(input_text)
        when :acp_tool, :io_bridge
          run_interactive(context, input_text)
        end
      end

      private

      # ── :none mode ────────────────────────────────────────────

      def run_simple(input_text)
        reply = @robot.run(input_text).reply
        SimpleAcp::Models::Message.agent(reply)
      end

      # ── interactive modes ─────────────────────────────────────

      def run_interactive(context, input_text)
        run_id = context.run_id
        entry  = Registry.fetch(run_id)

        if entry && context.resume_message
          # Resumed run — unblock the waiting robot thread
          entry.answer_queue.push(context.resume_message.text_content)
          monitor(context, entry)
        else
          # Fresh run — start robot in a background thread
          event_queue  = Queue.new
          answer_queue = Queue.new

          robot  = @robot
          thread = Thread.new do
            begin
              setup_interactive_mode(robot, event_queue, answer_queue)
              reply = robot.run(input_text).reply
              event_queue.push({ type: :done, reply: reply })
            rescue => e
              event_queue.push({ type: :error, error: e })
            ensure
              teardown_interactive_mode(robot)
              Registry.delete(run_id)
            end
          end

          entry = Registry::Entry.new(
            thread:       thread,
            event_queue:  event_queue,
            answer_queue: answer_queue
          )
          Registry.register(run_id, entry)

          monitor(context, entry)
        end
      end

      def monitor(context, entry)
        Enumerator.new do |yielder|
          event = entry.event_queue.pop
          case event[:type]
          when :ask
            yielder << context.await_message(event[:prompt])
          when :done
            yielder << SimpleAcp::Models::Message.agent(event[:reply])
          when :error
            raise event[:error]
          end
        end
      end

      # ── interactive setup / teardown ──────────────────────────

      def setup_interactive_mode(robot, event_queue, answer_queue)
        case @interactive
        when :acp_tool
          inject_acp_tool(robot, event_queue, answer_queue)
        when :io_bridge
          inject_io_bridge(robot, event_queue, answer_queue)
        end
      end

      def teardown_interactive_mode(robot)
        case @interactive
        when :acp_tool
          restore_tools(robot)
        when :io_bridge
          robot.input  = nil
          robot.output = nil
        end
      end

      def inject_acp_tool(robot, event_queue, answer_queue)
        tool = AskUserTool.new(robot: robot)
        tool.event_queue  = event_queue
        tool.answer_queue = answer_queue

        without_ask_user = robot.local_tools.reject do |t|
          t.is_a?(RobotLab::AskUser) || t.is_a?(AskUserTool)
        end
        robot.instance_variable_set(:@local_tools, without_ask_user + [tool])
        robot.instance_variable_set(:@_acp_injected_tool, tool)
      end

      def restore_tools(robot)
        injected = robot.instance_variable_get(:@_acp_injected_tool)
        return unless injected

        cleaned = robot.local_tools.reject { |t| t.equal?(injected) }
        robot.instance_variable_set(:@local_tools, cleaned)
        robot.remove_instance_variable(:@_acp_injected_tool)
      end

      def inject_io_bridge(robot, event_queue, answer_queue)
        bridge = IoBridge.new(event_queue: event_queue, answer_queue: answer_queue)
        robot.input  = bridge
        robot.output = bridge
      end
    end
  end
end
