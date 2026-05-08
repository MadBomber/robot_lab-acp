# frozen_string_literal: true

require "test_helper"

class RobotLab::ACP::RegistryTest < Minitest::Test
  Entry = RobotLab::ACP::Registry::Entry

  def make_entry
    Entry.new(
      thread:       Thread.new { sleep 1 },
      event_queue:  Queue.new,
      answer_queue: Queue.new
    )
  end

  def test_register_and_fetch
    entry = make_entry
    RobotLab::ACP::Registry.register("run-1", entry)
    assert_equal entry, RobotLab::ACP::Registry.fetch("run-1")
  ensure
    entry.thread.kill
  end

  def test_fetch_missing_returns_nil
    assert_nil RobotLab::ACP::Registry.fetch("nonexistent")
  end

  def test_delete_removes_entry
    entry = make_entry
    RobotLab::ACP::Registry.register("run-2", entry)
    RobotLab::ACP::Registry.delete("run-2")
    assert_nil RobotLab::ACP::Registry.fetch("run-2")
  ensure
    entry.thread.kill
  end

  def test_size_reflects_registered_entries
    assert_equal 0, RobotLab::ACP::Registry.size
    e1 = make_entry
    e2 = make_entry
    RobotLab::ACP::Registry.register("a", e1)
    RobotLab::ACP::Registry.register("b", e2)
    assert_equal 2, RobotLab::ACP::Registry.size
  ensure
    e1&.thread&.kill
    e2&.thread&.kill
  end

  def test_thread_safe_concurrent_registration
    threads = 10.times.map do |i|
      Thread.new do
        entry = Entry.new(thread: Thread.current, event_queue: Queue.new, answer_queue: Queue.new)
        RobotLab::ACP::Registry.register("run-#{i}", entry)
      end
    end
    threads.each(&:join)
    assert_equal 10, RobotLab::ACP::Registry.size
  end
end
