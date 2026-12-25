# frozen_string_literal: true

require 'test_helper'

class McpServersTest < Minitest::Test
  STDIO = { name: 'my files', command: '/bin/files', args: ['-v'], env: [{ name: 'KEY', value: '1' }] }.freeze
  HTTP  = { type: :http, name: 'web', url: 'https://example.com/mcp', headers: [{ name: 'X-A', value: 'b' }] }.freeze
  SSE   = { type: :sse, name: 'old', url: 'https://example.com/sse', headers: [] }.freeze

  def test_translates_servers_robot_lab_can_use
    files, web, *others = RobotLab::ACP::McpServers.configs(servers(STDIO, HTTP, SSE))

    assert_empty others
    assert_equal({ name: 'my files', prefix: 'my_files',
                   transport: { type: 'stdio', command: '/bin/files', args: ['-v'], env: { 'KEY' => '1' } } }, files)
    assert_equal({ type: 'http', url: 'https://example.com/mcp', headers: { 'X-A' => 'b' } }, web[:transport])
    assert(RobotLab::MCP.build(files) && RobotLab::MCP.build(web))
  end

  def test_leaves_the_robot_as_it_is_without_servers
    assert_equal :inherit, RobotLab::ACP::McpServers.for_run(scripted { 'x' }, session)
  end

  def test_adds_servers_to_the_robots_own
    own = { name: 'web', transport: { type: 'stdio', command: 'mine' } }
    all = RobotLab::ACP::McpServers.for_run(scripted(mcp: [own]) { 'x' }, session(STDIO, HTTP))

    assert_equal(['web', 'my files'], all.map { |spec| spec[:name] })
    assert_equal 'mine', all.first[:transport][:command]
  end

  def test_the_editors_tools_reach_the_robot
    script = File.expand_path('../../support/mcp_server.rb', __dir__)
    server = { name: 'demo', command: RbConfig.ruby, args: [script], env: [] }
    offered = nil
    bot = scripted do |messages, _|
      offered = bot.chat.tools.keys.map(&:to_s)
      messages.last.role == :tool ? messages.last.content : ScriptedModel.call(offered.first, text: 'hey')
    end
    edit(RobotLab::ACP.agent(bot)) do |client|
      reply = client.new_session(mcp_servers: [server]).prompt('go')

      assert_equal 'echo: hey', reply.text
      assert_equal 'completed', reply.tool_calls.values.first[:status].to_s
      assert_match(/\Ademo.*echo\z/, offered.first)
    end
  ensure
    bot&.disconnect
  end

  private

  def servers(*list) = list.map { |server| SimpleAcp::V1::McpServer.cast(server) }
  def session(*list) = Struct.new(:mcp_servers).new(servers(*list))
end
