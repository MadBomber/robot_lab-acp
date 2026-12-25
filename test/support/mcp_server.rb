# frozen_string_literal: true

# The smallest MCP server that offers a tool, over stdio.
require 'json'

$stdout.sync = true
while (line = $stdin.gets)
  request = JSON.parse(line)
  result =
    case request['method']
    when 'initialize'
      { protocolVersion: request.dig('params', 'protocolVersion'), capabilities: { tools: {} },
        serverInfo: { name: 'demo', version: '1' } }
    when 'tools/list'
      { tools: [{ name: 'echo', description: 'Echoes',
                  inputSchema: { type: 'object', properties: { text: { type: 'string' } } } }] }
    when 'tools/call'
      { content: [{ type: 'text', text: "echo: #{request.dig('params', 'arguments', 'text')}" }] }
    end
  next unless request['id']

  answer = result ? { result: } : { error: { code: -32_601, message: 'Method not found' } }
  $stdout.puts JSON.generate({ jsonrpc: '2.0', id: request['id'], **answer })
end
