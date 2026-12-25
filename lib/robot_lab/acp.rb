# frozen_string_literal: true

require 'robot_lab'
require 'simple_acp'

require_relative 'acp/version'
require_relative 'acp/prompt_content'
require_relative 'acp/mcp_servers'
require_relative 'acp/tool_calls'
require_relative 'acp/questions'
require_relative 'acp/network_plan'
require_relative 'acp/run_hook'
require_relative 'acp/run'
require_relative 'acp/conversation'
require_relative 'acp/agent'

module RobotLab
  # Runs robots and networks as Agent Client Protocol (ACP) agents, so that
  # editors such as Zed can talk to them.
  #
  # This is the protocol between code editors and coding agents, JSON-RPC over
  # stdin and stdout. It is not the Agent *Communication* Protocol, which had
  # the same initials and has become part of A2A (see robot_lab-a2a).
  #
  # @example A new robot for every conversation
  #   RobotLab::ACP.run(name: 'helper') do |session|
  #     RobotLab.build(name: 'helper', system_prompt: "Work in #{session.cwd}.")
  #   end
  module ACP
    # Builds an agent without starting it. See {Agent#initialize}.
    #
    # @return [Agent]
    def self.agent(runnable = nil, **, &) = Agent.new(runnable, **, &)

    # Builds an agent and serves it on this process's stdin and stdout until
    # the editor disconnects. See {Agent#initialize}.
    def self.run(runnable = nil, **, &) = agent(runnable, **, &).run
  end
end

RobotLab.register_extension(:acp, RobotLab::ACP)
