# frozen_string_literal: true

require "test_helper"

class RobotLab::ACP::ServerTest < Minitest::Test
  def test_add_robot_registers_with_acp_server
    server = RobotLab::ACP::Server.new
    robot  = build_mock_robot(reply: "hi")
    robot.define_singleton_method(:name)        { "helper" }
    robot.define_singleton_method(:description) { "A helpful bot" }

    server.add_robot(robot)
    assert server.acp_server.agents.key?("helper")
  end

  def test_add_robot_uses_override_name
    server = RobotLab::ACP::Server.new
    robot  = build_mock_robot
    robot.define_singleton_method(:name) { "original" }

    server.add_robot(robot, name: "overridden")
    assert server.acp_server.agents.key?("overridden")
    refute server.acp_server.agents.key?("original")
  end

  def test_add_robot_converts_underscores_to_hyphens
    server = RobotLab::ACP::Server.new
    robot  = build_mock_robot
    robot.define_singleton_method(:name) { "my_robot" }

    server.add_robot(robot)
    assert server.acp_server.agents.key?("my-robot"),
           "Expected underscore converted to hyphen for DNS label compliance"
  end

  def test_add_network_registers_with_given_name
    server  = RobotLab::ACP::Server.new
    network = Object.new
    network.define_singleton_method(:run) { |**_kwargs| Struct.new(:last_text_content).new("done") }

    server.add_network(network, name: "support-pipeline")
    assert server.acp_server.agents.key?("support-pipeline")
  end

  def test_add_network_converts_underscores_to_hyphens
    server  = RobotLab::ACP::Server.new
    network = Object.new
    network.define_singleton_method(:run) { |**_kwargs| Struct.new(:last_text_content).new("ok") }

    server.add_network(network, name: "my_pipeline")
    assert server.acp_server.agents.key?("my-pipeline")
  end

  def test_add_robot_returns_self_for_chaining
    server = RobotLab::ACP::Server.new
    robot  = build_mock_robot
    robot.define_singleton_method(:name) { "bot" }

    result = server.add_robot(robot)
    assert_equal server, result
  end

  def test_add_network_returns_self_for_chaining
    server  = RobotLab::ACP::Server.new
    network = Object.new
    network.define_singleton_method(:run) { |**_kwargs| Struct.new(:last_text_content).new("ok") }

    result = server.add_network(network, name: "net")
    assert_equal server, result
  end

  def test_to_app_returns_rack_app
    server = RobotLab::ACP::Server.new
    app    = server.to_app
    assert app.respond_to?(:call), "Expected to_app to return a Rack-compatible object"
  end

  def test_interactive_mode_passed_to_adapters
    server = RobotLab::ACP::Server.new(interactive: :acp_tool)
    robot  = build_mock_robot(reply: "done")
    robot.define_singleton_method(:name)        { "interactive-bot" }
    robot.define_singleton_method(:description) { "Bot with AskUser" }

    server.add_robot(robot)
    assert server.acp_server.agents.key?("interactive-bot")
  end

  def test_network_adapter_raises_on_interactive_mode
    server  = RobotLab::ACP::Server.new(interactive: :acp_tool)
    network = Object.new
    network.define_singleton_method(:run) { |**_kwargs| Struct.new(:last_text_content).new("ok") }

    assert_raises(ArgumentError) do
      server.add_network(network, name: "net")
    end
  end
end
