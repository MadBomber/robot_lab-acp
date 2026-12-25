# frozen_string_literal: true

module RobotLab
  module ACP
    # Shows a robot's tool calls in the editor, and asks the user about those
    # that need approval.
    class ToolCalls
      # What a tool does, guessed from its name; editors pick an icon by it.
      KINDS = {
        search:  /search|find|grep|glob|query/,
        delete:  /delete|remove/,
        move:    /move|rename/,
        edit:    /write|edit|update|create|patch|replace/,
        fetch:   /fetch|http|web|url|download/,
        execute: /run|exec|shell|bash|command|script|eval/,
        read:    /read|list|get|show|view|cat|load/
      }.freeze

      # Arguments that name a file, which the editor can then follow.
      PATHS = %w[path file_path file filename].freeze

      TITLE_LENGTH = 80

      # @param turn [SimpleAcp::Agent::Turn]
      # @param always_allowed [Set<String>] tools the user allowed for the rest of the conversation
      def initialize(turn, always_allowed: Set.new)
        @turn           = turn
        @always_allowed = always_allowed
        @lock           = Mutex.new
        @open           = Hash.new { |calls, key| calls[key] = [] }
      end

      # Shows a call while the block runs it.
      #
      # @param context [RobotLab::ToolCallHookContext]
      # :reek:TooManyStatements -- one call from start to end, with its failure.
      def around(context)
        name = context.tool_name
        args = context.tool_args
        call = take(name, args) || show(name, args)
        call.update(status: :in_progress)
        yield
        waiting?(context) ? keep(name, args, call) : report(call, context)
      rescue Exception => e # rubocop:disable Lint/RescueException -- shown, then raised again
        call&.fail(e.message)
        raise
      end

      # Asks whether a tool that requires approval may run.
      #
      # @param tool_call [RubyLLM::ToolCall]
      # @return [Boolean]
      def approve?(tool_call)
        name = tool_call.name
        return true if @always_allowed.include?(name)

        args = tool_call.arguments
        decide(name, args, show(name, args))
      rescue SimpleAcp::Cancelled
        false
      end

      # @return [Symbol] an ACP tool kind
      def kind(name) = KINDS.find { |_, pattern| pattern.match?(name.to_s.downcase) }&.first || :other

      # The tool's name and its first simple argument.
      def title(name, args)
        subject = args.values.find { |value| value.is_a?(String) || value.is_a?(Numeric) }.to_s.lines.first&.chomp
        [name, subject].compact.join(' ').then { |text| text.size > TITLE_LENGTH ? "#{text[0, TITLE_LENGTH - 1]}…" : text }
      end

      # @return [Array<String>] absolute paths of the files a call names
      def locations(args)
        args.filter_map { |name, value| File.expand_path(value, @turn.session.cwd) if PATHS.include?(name.to_s) && value.is_a?(String) }
      end

      private

      def show(name, args)
        @turn.tool_call(title(name, args), kind: kind(name), raw_input: args, locations: locations(args))
      end

      # :reek:ControlParameter -- the user's answer decides what the call shows.
      def decide(name, args, call)
        answer = call.ask_permission
        return call.fail('Not allowed') && false unless answer.allowed?

        @always_allowed << name if answer.always?
        keep(name, args, call)
        true
      rescue SimpleAcp::Cancelled
        call.fail('Cancelled')
        raise
      end

      # :reek:FeatureEnvy -- copies a result from robot_lab to the editor.
      def report(call, context)
        error = context.tool_error
        error ? call.fail(error.message) : call.complete(text(context.tool_result))
      end

      def text(result)
        case result
        when nil         then nil
        when Hash, Array then JSON.pretty_generate(result)
        else result.to_s
        end
      end

      # A tool from outside robot_lab that asked a question ran only up to it.
      # It is called again once the question is answered.
      def waiting?(context)
        name = context.tool_name.to_s
        chat = context.robot&.chat or return false
        chat.pending_questions.any? { |question| !question.approval? && question.tool_call&.name == name } ||
          chat.pending_tasks.any? { |task| task.tool_call&.name == name }
      end

      # Hooks do not see a call's id, so a call is found again by what it asks for.
      def keep(name, args, call) = @lock.synchronize { @open[key(name, args)] << call }
      def take(name, args)       = @lock.synchronize { @open[key(name, args)].shift }
      def key(name, args)        = [name.to_s, JSON.generate(args)]
    end
  end
end
