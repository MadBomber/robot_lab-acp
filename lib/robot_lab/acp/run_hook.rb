# frozen_string_literal: true

module RobotLab
  module ACP
    # Connects robot_lab's hooks to a {Run}. Hooks are classes, so each run
    # gets a class of its own.
    #
    # It is passed as a per-run hook, which reaches the robot, the robots of a
    # network, and every kind of tool, and is gone when the run ends.
    class RunHook < RobotLab::Hook
      class << self
        # @param run [Run]
        # @return [Class<RunHook>]
        def for(run)
          Class.new(self) do
            self.namespace = :acp
            define_singleton_method(:acp_run) { run }
          end
        end

        def around_run(context, &) = acp_run.around_robot(context, &)
        def around_tool_call(context, &) = acp_run.around_tool(context, &)
      end
    end
  end
end
