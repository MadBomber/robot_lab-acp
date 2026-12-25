# frozen_string_literal: true

require 'test_helper'

# Endings: limits, failures and cancellation.
class RunTest < Minitest::Test
  def test_reports_why_the_model_stopped
    assert_equal('max_tokens', ask(scripted { ScriptedModel.finish('cut', :max_tokens) }).stop_reason)
    assert_equal('refusal', ask(scripted { ScriptedModel.finish('no', :content_filter) }).stop_reason)
  end

  def test_too_many_tool_rounds_end_the_turn_and_not_the_session
    looping = true
    bot = scripted(local_tools: [tool('again') { 'more' }], max_tool_rounds: 2) do
      looping ? ScriptedModel.call('again') : 'fine now'
    end
    edit(RobotLab::ACP.agent(bot)) do |client|
      session = client.new_session

      assert_equal 'max_turn_requests', session.prompt('go').stop_reason
      looping = false

      assert_equal 'fine now', session.prompt('and now?').text
    end
  end

  def test_a_failure_reaches_the_user_and_the_session_goes_on
    broken = true
    bot = scripted { broken ? raise(RubyLLM::Error, 'invalid api key') : 'fine now' }
    edit(RobotLab::ACP.agent(bot)) do |client|
      session = client.new_session
      error   = assert_raises(SimpleAcp::InternalError) { session.prompt('go') }

      assert_equal 'helper failed: invalid api key', error.message
      broken = false

      assert_equal 'fine now', session.prompt('again').text
    end
  end

  def test_a_failure_inside_a_tool_round_leaves_a_usable_history
    fatal = Class.new(RobotLab::Tool) do
      self.raise_on_error = true
      description 'fails'
      def self.name = 'Fatal'
      def name = 'fatal'
      def execute = raise('kaput')
    end
    first = true
    bot = scripted(local_tools: [fatal.new]) { first ? ScriptedModel.call('fatal') : 'recovered' }
    edit(RobotLab::ACP.agent(bot)) do |client|
      session = client.new_session
      assert_raises(SimpleAcp::InternalError) { session.prompt('go') }
      first = false

      assert_equal 'recovered', session.prompt('again').text
    end
  end

  def test_cancel_stops_a_stream_and_the_next_prompt_works
    started = Queue.new
    bot = scripted do |messages, emit|
      next 'second answer' if last_user(messages) == 'again'

      started << true
      loop do
        emit.call('.')
        sleep 0.005
      end
    end
    edit(RobotLab::ACP.agent(bot)) do |client|
      session = client.new_session

      assert_predicate cancel_when(started, session), :cancelled?
      assert_equal 'second answer', session.prompt('again').text
    end
  end

  def test_cancel_answers_at_once_while_a_tool_blocks
    started = Queue.new
    release = Queue.new
    slow = tool('slow') do
      started << true
      release.pop
      'late'
    end
    after = 0
    bot = scripted(local_tools: [slow]) do |messages, _|
      next 'second answer' if last_user(messages) == 'again'

      after += 1
      ScriptedModel.call('slow')
    end
    edit(RobotLab::ACP.agent(bot)) do |client|
      session = client.new_session

      assert_predicate cancel_when(started, session), :cancelled?
      release << true

      assert_equal 'second answer', session.prompt('again').text
      assert_equal 1, after, 'the model was asked again after the cancel'
    end
  end

  def test_a_run_that_ignores_the_cancel_is_killed
    started = Queue.new
    stuck = tool('stuck') do
      started << true
      sleep
    end
    bot = scripted(local_tools: [stuck]) do |messages, _|
      last_user(messages) == 'again' ? 'second answer' : ScriptedModel.call('stuck')
    end
    agent = RobotLab::ACP.agent(name: 'x') { bot }
    agent.define_singleton_method(:new_session) do |session|
      session.data[:conversation] = RobotLab::ACP::Conversation.new(bot, grace: 0.05)
      nil
    end
    edit(agent) do |client|
      session = client.new_session

      assert_predicate cancel_when(started, session), :cancelled?
      assert_equal 'second answer', session.prompt('again').text
    end
  end

  def test_a_cancel_left_over_from_an_earlier_run_does_not_stop_the_next
    bot = scripted { 'fine' }
    bot.chat.cancel

    assert_equal 'fine', ask(bot).text
  end

  def test_handlers_are_only_borrowed
    bot = scripted { 'x' }
    ask(bot)

    assert_nil bot.instance_variable_get(:@on_tool_approval)
    assert_nil bot.instance_variable_get(:@on_input_request)
  end

  private

  def tool(name, &) = RobotLab::Tool.create(name:, description: name, &)

  def cancel_when(started, session)
    prompt = Thread.new { session.prompt('go') }

    assert started.pop(timeout: 5), 'the run did not start'
    session.cancel
    prompt.join(5)&.value || flunk('the cancel did not end the prompt')
  end
end
