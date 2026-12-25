# frozen_string_literal: true

module RobotLab
  module ACP
    # Shows a network's tasks as a plan that completes step by step.
    class NetworkPlan
      # @param turn [SimpleAcp::Agent::Turn]
      # @param network [RobotLab::Network]
      def initialize(turn, network)
        tasks  = network.to_h
        @turn  = turn
        @lock  = Mutex.new
        # An optional task may never run, so it is listed once it does.
        @steps = (tasks[:tasks].map(&:to_s) - tasks[:optional_tasks].to_a.map(&:to_s)).to_h { |name| [name, :pending] }
      end

      # Marks a task's step while the block runs it.
      #
      # @param task [RobotLab::Task, nil] nil for a robot run by another robot
      def around(task)
        return yield unless task

        name = task.name.to_s
        mark(name, :in_progress)
        yield.tap { mark(name, :completed) }
      end

      private

      def mark(name, status)
        @lock.synchronize do
          @steps[name] = status
          @turn.plan(@steps)
        end
      rescue SimpleAcp::Cancelled
        raise RubyLLM::CancelledError
      end
    end
  end
end
