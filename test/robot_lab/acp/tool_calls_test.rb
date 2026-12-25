# frozen_string_literal: true

require 'test_helper'

class ToolCallsTest < Minitest::Test
  class DeleteFile < RobotLab::Tool
    description 'Deletes a file'
    parameter :path, type: 'string', description: 'The file'
    requires_approval

    def name = 'delete_file'
    def execute(path:) = "deleted #{path}"
  end

  # From outside robot_lab, like the tools of an MCP server.
  class Outside < RubyLLM::Tool
    description 'Asks before it works'
    def name = 'outside'
    def execute = "booked: #{ask('Window or aisle?', choices: %w[window aisle])}"
  end

  def test_shows_a_call_with_its_arguments_file_and_result
    read = RobotLab::Tool.create(name: 'read_file', description: 'r') { |args| "contents of #{args[:path]}" }
    reply = ask(scripted(local_tools: [read], &calls_then_reports('read_file', path: 'a.txt')))
    call  = reply.tool_calls.values.first

    assert_equal 1, reply.tool_calls.size
    assert_equal ['read_file a.txt', 'read', 'completed'], call.values_at(:title, :kind, :status).map(&:to_s)
    assert_equal File.expand_path('a.txt'), call[:locations].first[:path]
    assert_equal 'contents of a.txt', call[:content].first[:content][:text]
    assert_equal 'Result: contents of a.txt', reply.text
  end

  def test_shows_a_failing_call_and_lets_the_model_go_on
    broken = RobotLab::Tool.create(name: 'broken', description: 'b') { raise 'kaput' }
    reply  = ask(scripted(local_tools: [broken], &calls_then_reports('broken')))

    assert_equal 'failed', reply.tool_calls.values.first[:status].to_s
    assert_match(/kaput/, reply.text)
  end

  def test_shows_structured_results_as_json
    data  = RobotLab::Tool.create(name: 'stats', description: 's') { { lines: 3 } }
    reply = ask(scripted(local_tools: [data], &calls_then_reports('stats')))

    assert_equal({ 'lines' => 3 }, JSON.parse(reply.tool_calls.values.first[:content].first[:content][:text]))
  end

  def test_an_approved_call_runs_and_is_shown_once
    reply = ask(deleter, permission: :allow)

    assert_equal 'Result: deleted a.txt', reply.text
    assert_equal(['completed'], reply.tool_calls.values.map { |call| call[:status].to_s })
  end

  def test_a_rejected_call_does_not_run
    reply = ask(deleter, permission: :reject)

    refute_match(/deleted a.txt/, reply.text)
    assert_equal(['failed'], reply.tool_calls.values.map { |call| call[:status].to_s })
  end

  def test_always_allow_lasts_for_the_session
    asked  = 0
    always = lambda do |_request|
      asked += 1
      'allow_always'
    end
    edit(RobotLab::ACP.agent(deleter), permission: always) do |client|
      session = client.new_session
      2.times { session.prompt('go') }

      assert_equal 1, asked
      client.new_session.prompt('go')

      assert_equal 2, asked
    end
  end

  def test_a_robot_with_an_approval_policy_keeps_it
    never = ->(_) { flunk 'the user was asked' }

    assert_equal 'Result: deleted a.txt', ask(deleter(tool_approval: :approve), permission: never).text
    refute_match(/deleted a.txt/, ask(deleter(on_tool_approval: ->(_) { false }), permission: never).text)
  end

  def test_cancel_while_the_user_is_asked
    waiting = Queue.new
    patient = lambda do |_request|
      waiting << true
      sleep 1
      :allow
    end
    edit(RobotLab::ACP.agent(deleter), permission: patient) do |client|
      session = client.new_session
      prompt  = Thread.new { session.prompt('go') }
      waiting.pop(timeout: 5)
      session.cancel

      assert_predicate prompt.value, :cancelled?
      assert_equal 'end_turn', session.prompt('go').stop_reason
    end
  end

  def test_a_tool_that_stops_to_ask_is_shown_as_one_call
    reply = ask(scripted(local_tools: [Outside.new], &calls_then_reports('outside')), permission: ->(_) { '1' })
    calls = reply.tool_calls.values.select { |call| call[:title] == 'outside' }

    assert_equal 'Result: booked: aisle', reply.text
    assert_equal(['completed'], calls.map { |call| call[:status].to_s })
  end

  def test_guesses_the_kind_from_the_name
    calls = RobotLab::ACP::ToolCalls.new(nil)
    kinds = { 'ReadFile' => :read, 'write_file' => :edit, 'grep' => :search, 'bash' => :execute,
              'web_fetch' => :fetch, 'rename' => :move, 'ponder' => :other }

    kinds.each { |name, kind| assert_equal kind, calls.kind(name), name }
  end

  def test_keeps_titles_short
    calls = RobotLab::ACP::ToolCalls.new(nil)

    assert_equal 80, calls.title('bash', { command: 'x' * 200 }).size
    assert_equal 'bash ls', calls.title('bash', { command: "ls\npwd" })
    assert_equal 'now', calls.title('now', {})
  end

  private

  def deleter(**) = scripted(local_tools: [DeleteFile.new], **, &calls_then_call_again)

  # Calls the tool once for every prompt.
  def calls_then_call_again = calls_then_reports('delete_file', path: 'a.txt')
end
