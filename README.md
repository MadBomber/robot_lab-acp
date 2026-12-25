# robot_lab-acp

`robot_lab-acp` runs [RobotLab](https://github.com/MadBomber/robot_lab) robots and networks inside code editors. It speaks the [Agent Client Protocol (ACP)](https://agentclientprotocol.com), which Zed and other editors use to talk to coding agents, through the [simple_acp](https://github.com/MadBomber/simple_acp) gem.

> **Which ACP?** This is the Agent *Client* Protocol: an editor starts your program and talks to it over stdin and stdout. An earlier gem of this name served the Agent *Communication* Protocol over HTTP, which has since become part of A2A. For that, use [robot_lab-a2a](https://github.com/MadBomber/robot_lab-a2a).

## Quick start

```bash
bundle add robot_lab-acp
```

```ruby
# agent.rb
require "robot_lab/acp"

RobotLab::ACP.run(name: "helper", title: "My Helper") do |session|
  RobotLab.build(
    name: "helper",
    system_prompt: "You help with the project in #{session.cwd}.",
    local_tools: [RobotLab::AskUser]
  )
end
```

Then tell the editor how to start it. In Zed's settings:

```json
"agent_servers": {
  "My Helper": {
    "type": "custom",
    "command": "/path/to/ruby",
    "args": ["-rbundler/setup", "/path/to/agent.rb"],
    "env": { "BUNDLE_GEMFILE": "/path/to/Gemfile" }
  }
}
```

## What the editor shows

| In RobotLab | In the editor |
|---|---|
| Streamed text and thinking | The reply and the thoughts, as they arrive |
| Any tool call, MCP tools included | A tool call with its arguments, file and result |
| A tool with `requires_approval` | Allow / Always allow / Reject |
| `RobotLab::AskUser`, a `RubyLLM::Tool`'s `ask`, a question from an MCP server | A form, or buttons |
| A network's tasks | A plan that completes step by step |
| MCP servers set up in the editor | Tools the robot can use |
| The stop button | The robot stops |

Robots need no changes for this. Tools are found, approvals are asked and questions are answered through robot_lab's own hooks.

## Meet Captain Nitpick

A pirate who roasts your code, running on qwen4 in LM Studio:

```bash
bundle exec ruby examples/run 04_captain_nitpick ~/my/project
```

## Documentation

- [Overview](docs/index.md)
- [Getting started](docs/getting-started.md)
- [Tools and questions](docs/tools-and-questions.md)
- [Sessions, cancelling and limits](docs/sessions.md)
- [Examples](docs/examples.md)

## Development

```bash
bin/setup                              # install dependencies
rake test                              # run the tests
asgard quality                         # run all quality gates
bundle exec ruby examples/run 01_robot # run a demo, no model needed
```

## License

MIT
