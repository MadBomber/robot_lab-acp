# frozen_string_literal: true

require 'test_helper'

class AgentTest < Minitest::Test
  def test_registers_as_an_extension
    assert_same RobotLab::ACP, RobotLab.extension(:acp)
  end

  def test_streams_the_reply
    chunks = []
    bot = scripted do |_messages, emit|
      emit.call('Good ')
      emit.call('day')
      'Good day'
    end
    reply = ask(bot, on_update: ->(update, _) { chunks << update.content.text if update.respond_to?(:content) })

    assert_equal ['Good ', 'day'], chunks
    assert_equal 'Good day', reply.text
    assert_equal 'end_turn', reply.stop_reason
  end

  def test_says_the_reply_of_a_model_that_does_not_stream
    assert_equal('all at once', ask(scripted { 'all at once' }).text)
  end

  def test_shows_thinking_apart_from_the_reply
    reply = ask(scripted do |_messages, emit|
      emit.call(nil, thinking: 'hmm')
      emit.call('yes')
      'yes'
    end)

    assert_equal 'hmm', reply.thoughts
    assert_equal 'yes', reply.text
  end

  def test_takes_its_name_from_the_robot_and_reports_what_it_can_do
    agent = RobotLab::ACP.agent(scripted('scout') { 'x' }, version: '2.0', title: 'Scout', accepts: [:image])
    edit(agent) do |client|
      assert_equal %w[scout 2.0 Scout], [client.agent_info.name, client.agent_info.version, client.agent_info.title]
      assert client.supports?(:prompt_capabilities, :image)
      assert client.supports?(:prompt_capabilities, :embedded_context)
      assert client.supports?(:mcp_capabilities, :http)
      refute client.supports?(:load_session)
    end
  end

  def test_the_block_builds_a_robot_for_each_session_with_its_folder
    folders = []
    agent = RobotLab::ACP.agent(name: 'x') do |session|
      folders << session.cwd
      scripted { |messages, _| "#{messages.count { |m| m.role == :user }} prompts" }
    end
    edit(agent) do |client|
      first  = client.new_session(cwd: '/usr')
      second = client.new_session(cwd: '/tmp')
      first.prompt('a')

      assert_equal '2 prompts', first.prompt('b').text
      assert_equal '1 prompts', second.prompt('c').text
    end
    assert_equal %w[/usr /tmp], folders
  end

  def test_one_robot_keeps_the_histories_of_its_sessions_apart
    bot = scripted(system_prompt: 'Be brief.') do |messages, _|
      messages.map { |message| "#{message.role}:#{message.content}" }.join(' ')
    end
    edit(RobotLab::ACP.agent(bot)) do |client|
      first  = client.new_session
      second = client.new_session
      first.prompt('one')

      assert_equal 'system:Be brief. user:two', second.prompt('two').text
      assert_equal 'system:Be brief. user:one assistant:system:Be brief. user:one user:three', first.prompt('three').text
    end
  end

  def test_sessions_with_robots_of_their_own_run_at_the_same_time
    both  = Queue.new
    agent = RobotLab::ACP.agent(name: 'x') do
      scripted do
        both << true
        sleep 0.01 until both.size == 2
        'done'
      end
    end
    edit(agent) do |client|
      threads = Array.new(2) { client.new_session }.map { |session| Thread.new { session.prompt('go').text } }

      assert_equal(%w[done done], threads.map { |thread| thread.join(5)&.value })
    end
  end

  def test_closing_a_session_disconnects_its_robot
    closed = Queue.new
    agent  = RobotLab::ACP.agent(name: 'x') do
      scripted { 'x' }.tap { |bot| bot.define_singleton_method(:disconnect) { closed << true } }
    end
    edit(agent) do |client|
      client.new_session.close

      assert closed.pop(timeout: 5)
    end
  end

  def test_closing_a_session_leaves_a_shared_robot_connected
    bot = scripted { 'still here' }
    bot.define_singleton_method(:disconnect) { raise 'disconnected' }
    edit(RobotLab::ACP.agent(bot)) do |client|
      client.new_session.close

      assert_equal 'still here', client.new_session.prompt('hi').text
    end
  end

  def test_needs_a_robot_or_a_block_but_not_both
    assert_raises(ArgumentError) { RobotLab::ACP.agent }
    assert_raises(ArgumentError) { RobotLab::ACP.agent(scripted { 'x' }) { 'x' } }
  end

  def test_refuses_what_is_not_a_robot
    error = assert_raises(ArgumentError) { RobotLab::ACP.agent('text') }

    assert_match(/robot or network, got String/, error.message)
  end

  def test_run_serves_stdio
    script = <<~RUBY
      require 'robot_lab/acp'
      require #{File.expand_path('../../../examples/scripted_model', __dir__).inspect}
      RobotLab::ACP.run(name: 'child') do
        puts 'printing does not disturb the protocol'
        ScriptedModel.install(RobotLab.build(name: 'child', model: 'gpt-5-mini')) { 'from a process' }
      end
    RUBY
    command = [RbConfig.ruby, '-I', File.expand_path('../../../lib', __dir__), '-e', script]
    client  = SimpleAcp.connect(*command)

    assert_equal 'from a process', client.new_session.prompt('hi').text
  ensure
    client&.close
  end
end
