# frozen_string_literal: true

require 'test_helper'

class NetworkTest < Minitest::Test
  def test_answers_with_the_last_robot_and_shows_the_plan
    plans = []
    reply = ask(pipeline, 'topic', on_update: ->(update, _) { plans << statuses(update) if update.respond_to?(:entries) })

    assert_equal 'edited draft of topic', reply.text
    assert_equal [%w[in_progress pending], %w[completed pending], %w[completed in_progress], %w[completed completed]], plans
    assert_equal %w[write edit], reply.plan.map(&:content)
  end

  def test_an_optional_task_is_listed_once_it_runs
    first  = scripted('first') { 'x' }
    second = scripted('second') { 'y' }
    network = RobotLab.create_network(name: 'n') do
      task :one, first, depends_on: :none
      task :two, second, depends_on: :optional
    end

    assert_equal %w[one], ask(network).plan.map(&:content)
  end

  def test_robots_in_a_network_use_tools_and_ask_the_user
    remover = ToolCallsTestTool.new
    bot     = scripted('r', local_tools: [remover], &calls_then_reports('wipe'))
    network = RobotLab.create_network(name: 'n') { task :wipe, bot, depends_on: :none }
    reply   = ask(network, permission: :allow)

    assert_equal 'Result: wiped', reply.text
    assert_equal 1, reply.tool_calls.size
  end

  def test_cancel_keeps_the_robots_that_follow_from_starting
    started = Queue.new
    reached = false
    first = scripted('first') do |_messages, emit|
      started << true
      loop do
        emit.call('.')
        sleep 0.005
      end
    end
    second  = scripted('second') { reached = true }
    network = RobotLab.create_network(name: 'n') do
      task :one, first, depends_on: :none
      task :two, second, depends_on: [:one]
    end
    edit(RobotLab::ACP.agent(network)) do |client|
      session = client.new_session
      prompt  = Thread.new { session.prompt('go') }
      started.pop(timeout: 5)
      session.cancel

      assert_predicate prompt.value, :cancelled?
      ScriptedModel.install(first) { 'one' }
      ScriptedModel.install(second) { 'two' }

      refute reached
      assert_equal 'two', session.prompt('again').text
    end
  end

  class ToolCallsTestTool < RobotLab::Tool
    description 'Wipes'
    requires_approval
    def name = 'wipe'
    def execute = 'wiped'
  end

  private

  def pipeline
    writer = scripted('writer') { |messages, _| "draft of #{last_user(messages)}" }
    editor = scripted('editor') { |messages, _| "edited #{last_user(messages)}" }
    RobotLab.create_network(name: 'pipeline') do
      task :write, writer, depends_on: :none
      task :edit, editor, depends_on: [:write]
    end
  end

  def statuses(plan) = plan.entries.map { |entry| entry.status.to_s }
end
