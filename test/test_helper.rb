# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "robot_lab/acp"
require "minitest/autorun"
require "minitest/pride"

RubyLLM.configure { |c| c.anthropic_api_key = "test-key-for-unit-tests" }
RobotLab.config.logger = Logger.new(nil)

module ACPTestHelpers
  def build_robot(name: "test_bot", system_prompt: "You are helpful.", **opts)
    RobotLab::Robot.new(name: name, system_prompt: system_prompt, **opts)
  end

  def build_mock_robot(reply: "hello")
    robot      = build_robot
    mock_reply = reply
    result_klass = Struct.new(:reply, :last_text_content)
    robot.define_singleton_method(:run) { |_msg| result_klass.new(mock_reply, mock_reply) }
    robot
  end

  def fake_context(run_id: "run-123", input_text: "hello", resume_text: nil)
    msg = SimpleAcp::Models::Message.user(input_text)
    ctx = Object.new
    ctx.define_singleton_method(:run_id)       { run_id }
    ctx.define_singleton_method(:input)        { [msg] }
    ctx.define_singleton_method(:resume_message) do
      resume_text ? SimpleAcp::Models::Message.user(resume_text) : nil
    end
    ctx.define_singleton_method(:await_message) do |prompt|
      request = SimpleAcp::Models::MessageAwaitRequest.new(message: prompt)
      SimpleAcp::Server::RunYieldAwait.new(request: request)
    end
    ctx
  end
end

class Minitest::Test
  include ACPTestHelpers

  def teardown
    RobotLab::ACP::Registry.clear
  end
end
