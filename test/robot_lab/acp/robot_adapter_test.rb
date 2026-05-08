# frozen_string_literal: true

require "test_helper"

class RobotLab::ACP::RobotAdapterTest < Minitest::Test
  # ── constructor validation ────────────────────────────────────

  def test_raises_on_unknown_interactive_mode
    assert_raises(ArgumentError) do
      RobotLab::ACP::RobotAdapter.new(build_mock_robot, interactive: :telepathy)
    end
  end

  # ── :none mode ────────────────────────────────────────────────

  def test_none_mode_returns_agent_message
    robot   = build_mock_robot(reply: "pong")
    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :none)
    result  = adapter.call(fake_context(input_text: "ping"))

    assert_instance_of SimpleAcp::Models::Message, result
    assert_equal "pong", result.text_content
  end

  def test_none_mode_passes_input_text_to_robot
    received = nil
    robot    = build_mock_robot
    original = robot.method(:run)
    robot.define_singleton_method(:run) do |msg|
      received = msg
      original.call(msg)
    end

    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :none)
    adapter.call(fake_context(input_text: "hello world"))
    assert_equal "hello world", received
  end

  # ── :acp_tool mode ────────────────────────────────────────────

  def test_acp_tool_fresh_run_registers_entry
    robot   = build_mock_robot(reply: "done")
    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :acp_tool)
    ctx     = fake_context(run_id: "run-acp-1")

    result = adapter.call(ctx)
    result.each { } rescue nil  # exhaust the enumerator

    # Thread cleans up entry on completion — wait briefly
    sleep 0.1
    assert_nil RobotLab::ACP::Registry.fetch("run-acp-1")
  end

  def test_acp_tool_injects_ask_user_tool
    injected_tools = nil
    robot    = build_mock_robot
    original = robot.method(:run)
    robot.define_singleton_method(:run) do |msg|
      injected_tools = local_tools.dup
      original.call(msg)
    end

    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :acp_tool)
    result  = adapter.call(fake_context(run_id: "run-inject"))
    result.each { } rescue nil
    sleep 0.1

    assert injected_tools.any? { |t| t.is_a?(RobotLab::ACP::AskUserTool) },
           "Expected AskUserTool to be injected during run"
  end

  def test_acp_tool_restores_tools_after_run
    robot        = build_mock_robot(reply: "done")
    original_count = robot.local_tools.length
    adapter      = RobotLab::ACP::RobotAdapter.new(robot, interactive: :acp_tool)

    result = adapter.call(fake_context(run_id: "run-restore"))
    result.each { } rescue nil
    sleep 0.1

    assert_equal original_count, robot.local_tools.length
  end

  # ── :io_bridge mode ──────────────────────────────────────────

  def test_io_bridge_injects_bridge_as_input_output
    captured_input  = nil
    captured_output = nil
    robot    = build_mock_robot
    original = robot.method(:run)
    robot.define_singleton_method(:run) do |msg|
      captured_input  = input
      captured_output = output
      original.call(msg)
    end

    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :io_bridge)
    result  = adapter.call(fake_context(run_id: "run-bridge"))
    result.each { } rescue nil
    sleep 0.1

    assert_instance_of RobotLab::ACP::IoBridge, captured_input
    assert_instance_of RobotLab::ACP::IoBridge, captured_output
  end

  def test_io_bridge_restores_input_output_after_run
    robot   = build_mock_robot(reply: "done")
    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :io_bridge)

    result = adapter.call(fake_context(run_id: "run-bridge-restore"))
    result.each { } rescue nil
    sleep 0.1

    assert_nil robot.input
    assert_nil robot.output
  end

  # ── resume path ───────────────────────────────────────────────

  def test_resume_pushes_answer_to_existing_entry
    event_queue  = Queue.new
    answer_queue = Queue.new
    received_answer = nil

    thread = Thread.new do
      received_answer = answer_queue.pop
      event_queue.push({ type: :done, reply: "finished" })
    end

    entry = RobotLab::ACP::Registry::Entry.new(
      thread:       thread,
      event_queue:  event_queue,
      answer_queue: answer_queue
    )
    RobotLab::ACP::Registry.register("run-resume", entry)

    robot   = build_mock_robot
    adapter = RobotLab::ACP::RobotAdapter.new(robot, interactive: :acp_tool)
    ctx     = fake_context(run_id: "run-resume", resume_text: "my answer")

    result = adapter.call(ctx)
    result.each { }

    thread.join(1)
    assert_equal "my answer", received_answer
  end
end
