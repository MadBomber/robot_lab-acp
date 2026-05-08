# frozen_string_literal: true

require "test_helper"

class RobotLab::ACP::AskUserToolTest < Minitest::Test
  def setup
    @event_queue  = Queue.new
    @answer_queue = Queue.new
    @tool         = RobotLab::ACP::AskUserTool.new
    @tool.event_queue  = @event_queue
    @tool.answer_queue = @answer_queue
  end

  def test_raises_without_injected_queues
    bare = RobotLab::ACP::AskUserTool.new
    assert_raises(RuntimeError) { bare.execute(question: "test?") }
  end

  def test_pushes_ask_event_with_question
    Thread.new { @answer_queue.push("Alice") }
    @tool.execute(question: "What is your name?")

    event = @event_queue.pop
    assert_equal :ask, event[:type]
    assert_includes event[:prompt].text_content, "What is your name?"
  end

  def test_returns_answer_from_queue
    Thread.new { @answer_queue.push("Ruby") }
    result = @tool.execute(question: "Favourite language?")
    assert_equal "Ruby", result
  end

  def test_formats_choices_in_prompt
    Thread.new { @answer_queue.push("2") }
    @tool.execute(question: "Pick one:", choices: ["Red", "Blue"])

    event = @event_queue.pop
    prompt_text = event[:prompt].text_content
    assert_includes prompt_text, "1. Red"
    assert_includes prompt_text, "2. Blue"
  end

  def test_returns_default_when_answer_is_blank
    Thread.new { @answer_queue.push("") }
    result = @tool.execute(question: "Continue?", default: "yes")
    assert_equal "yes", result
  end

  def test_returns_answer_when_default_present_but_answer_given
    Thread.new { @answer_queue.push("no") }
    result = @tool.execute(question: "Continue?", default: "yes")
    assert_equal "no", result
  end

  def test_includes_default_hint_in_prompt
    Thread.new { @answer_queue.push("") }
    @tool.execute(question: "OK?", default: "yes")

    event = @event_queue.pop
    assert_includes event[:prompt].text_content, "Default: yes"
  end

  def test_is_a_robot_lab_tool
    assert @tool.is_a?(RobotLab::Tool)
  end
end
