# frozen_string_literal: true

require "test_helper"

class RobotLab::ACP::IoBridgeTest < Minitest::Test
  def setup
    @event_queue  = Queue.new
    @answer_queue = Queue.new
    @bridge       = RobotLab::ACP::IoBridge.new(
      event_queue:  @event_queue,
      answer_queue: @answer_queue
    )
  end

  def test_gets_sends_ask_event_and_returns_answer
    Thread.new { @answer_queue.push("Hello") }
    result = @bridge.gets
    assert_equal "Hello\n", result

    event = @event_queue.pop
    assert_equal :ask, event[:type]
  end

  def test_buffered_output_becomes_prompt
    @bridge.puts "What is your name?"
    Thread.new { @answer_queue.push("Bob") }
    @bridge.gets

    event = @event_queue.pop
    assert_includes event[:prompt].text_content, "What is your name?"
  end

  def test_buffer_cleared_after_gets
    @bridge.puts "First prompt"
    Thread.new { @answer_queue.push("answer1") }
    @bridge.gets
    @event_queue.pop  # consume first event

    @bridge.puts "Second prompt"
    Thread.new { @answer_queue.push("answer2") }
    @bridge.gets

    event = @event_queue.pop
    assert_includes event[:prompt].text_content, "Second prompt"
    refute_includes event[:prompt].text_content, "First prompt"
  end

  def test_fallback_prompt_when_buffer_empty
    Thread.new { @answer_queue.push("x") }
    @bridge.gets

    event = @event_queue.pop
    assert_includes event[:prompt].text_content, "Input required:"
  end

  def test_print_accumulates_in_buffer
    @bridge.print "Hello "
    @bridge.print "World"
    Thread.new { @answer_queue.push("ok") }
    @bridge.gets

    event = @event_queue.pop
    assert_includes event[:prompt].text_content, "Hello World"
  end

  def test_write_returns_byte_count
    result = @bridge.write("test")
    assert_equal 4, result
  end

  def test_flush_returns_self
    assert_equal @bridge, @bridge.flush
  end
end
