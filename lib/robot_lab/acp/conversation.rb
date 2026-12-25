# frozen_string_literal: true

module RobotLab
  module ACP
    # The robot or network behind one ACP session.
    class Conversation
      # Seconds a cancelled run gets to stop by itself before its thread is
      # killed. A run stops at the model's next streamed chunk or when the
      # current tool returns.
      CANCEL_GRACE = 10

      # Hands out conversations with one robot or network.
      class Shared
        def initialize(runnable)
          @runnable = runnable
          @lock     = Mutex.new
          @start    = Conversation.histories(runnable)
        end

        # @return [Conversation] one that begins where the robot stood when it was passed in
        def conversation = Conversation.new(@runnable, lock: @lock, histories: @start)
      end

      # @return [Hash{Robot => Array<RubyLLM::Message>}]
      def self.histories(runnable) = runnable.crew.to_h { |robot| [robot, robot.messages.dup] }.compare_by_identity

      attr_reader :runnable, :always_allowed

      # @param lock [Mutex] held while the robot runs
      # @param histories [Hash, nil] given when other conversations use the same robot
      def initialize(runnable, lock: Mutex.new, histories: nil, grace: CANCEL_GRACE)
        @runnable       = runnable
        @lock           = lock
        @histories      = histories
        @grace          = grace
        @always_allowed = Set.new
      end

      # Answers a prompt. A cancel ends it at once, while the run stops in the
      # background; the next prompt waits for that.
      #
      # @param turn [SimpleAcp::Agent::Turn]
      # @return [Symbol, nil] the stop reason, nil for a normal end
      def answer(turn)
        run     = Run.new(self, turn)
        outcome = Thread::Queue.new
        worker  = start(run, outcome)
        key     = turn.on_cancel { stop(run, worker, outcome) }
        result  = outcome.pop
        raise result if result.is_a?(Exception)

        result
      ensure
        turn.scope.off_cancel(key) if key
      end

      # Releases what the robots hold, unless other conversations use them. A
      # run still going is cancelled only after this returns, so do not wait.
      def close
        return if shared?

        Thread.new { @lock.synchronize { runnable.crew.each(&:disconnect) } }
      end

      def shared? = !@histories.nil?

      private

      # :reek:TooManyStatements -- the body of one thread: run under the lock and hand over the outcome.
      def start(run, outcome)
        Thread.new do
          Thread.current.report_on_exception = false
          outcome << @lock.synchronize { with_history { run.call } }
        rescue StandardError, NotImplementedError => e
          outcome << e
        end
      end

      # :reek:FeatureEnvy -- joins or kills the thread it is given.
      def stop(run, worker, outcome)
        run.cancel
        outcome << :cancelled
        Thread.new { worker.join(@grace) || worker.kill }
      end

      def with_history
        @histories&.each { |robot, messages| robot.replace_messages(messages) }
        yield
      ensure
        @histories = Conversation.histories(runnable) if @histories
      end
    end
  end
end
