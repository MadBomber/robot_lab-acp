# Getting started

Needs Ruby 4.0.9 or later, and an API key or local model that RobotLab can use.

```ruby
# Gemfile
gem "robot_lab-acp"
```

## Write the agent

```ruby
# agent.rb
require "robot_lab/acp"

RobotLab::ACP.run(name: "helper", title: "My Helper", version: "1.0") do |session|
  RobotLab.build(name: "helper", system_prompt: "You help with the project in #{session.cwd}.")
end
```

The block runs once for every conversation, so each has a robot of its own.

| Option | Meaning |
|---|---|
| `name:` | Name of the agent. Defaults to the robot's, or `robot_lab`. |
| `title:` | Name for people to read. |
| `version:` | Version of your agent. |
| `accepts:` | `[:image, :audio]`, if the model can take them. |

You can pass a robot or network instead of a block: `RobotLab::ACP.run(robot)`. See [Sessions](sessions.md#one-robot-for-everything) for what that costs.

`RobotLab::ACP.agent` takes the same arguments and returns the agent without starting it. It is a `SimpleAcp::Agent`, so all of simple_acp works with it.

## Add it to an editor

In Zed's settings:

```json
"agent_servers": {
  "My Helper": {
    "type": "custom",
    "command": "/path/to/ruby",
    "args": ["-rbundler/setup", "/path/to/agent.rb"],
    "env": {
      "BUNDLE_GEMFILE": "/path/to/Gemfile",
      "ANTHROPIC_API_KEY": "..."
    }
  }
}
```

Use full paths. The editor may not see the Ruby version or the environment variables that your shell sets, and it starts the agent in a folder of its choosing.

## Try it without an editor

```ruby
require "simple_acp"

client = SimpleAcp.connect("ruby", "agent.rb", permission: :allow)
puts client.new_session.prompt("Hello").text
client.close
```

## If something goes wrong

- A failed run shows its message in the editor, for example `helper failed: invalid api key`.
- Printing is safe: `puts` goes to stderr, not into the protocol. Editors keep what is written there in a log.
- Zed shows every message with `dev: open acp logs`.
