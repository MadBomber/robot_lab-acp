# Tools and questions

## Tools

Robots run with the tools they were built with, and every call is shown: `RobotLab::Tool`, plain `RubyLLM::Tool` and MCP tools, in single robots and in networks.

The icon is guessed from the tool's name (`read_file` reads, `bash` executes). An argument called `path`, `file_path`, `file` or `filename` is passed on, so the editor can follow the robot from file to file.

## Approval

A tool that declares `requires_approval` waits for the user:

```ruby
class DeleteBranch < RobotLab::Tool
  description "Deletes a git branch"
  parameter :branch, type: "string", description: "The branch"
  requires_approval

  def execute(branch:) = system("git", "branch", "-D", branch)
end
```

"Always allow" lasts for the conversation and covers every call of that tool, whatever its arguments.

A tool **without** `requires_approval` runs without asking. Declare it on every tool that changes something.

A robot built with `on_tool_approval:` or `tool_approval: :approve` keeps its own policy, and the user is not asked.

## Questions

`RobotLab::AskUser` works as it is. It is answered in the editor and never touches the terminal.

| The editor | Question with choices | Open question |
|---|---|---|
| has forms | a form | a form |
| has no forms | a button for each choice | the robot is told to ask in its reply |

The same goes for questions a `RubyLLM::Tool` asks with `ask` and for those of MCP servers. Without forms, only a question with one field and choices can be answered; others are declined. A robot built with `on_input_request:` answers these itself.

!!! warning "`ask` in a `RobotLab::Tool`"
    `ask` does not work in a subclass of `RobotLab::Tool`: robot_lab (as of 0.6.4) reports the question as an error of the tool. Use a plain `RubyLLM::Tool` for it.

## MCP servers from the editor

Editors pass on the MCP servers the user has set up. A single robot gets them in addition to its own, with the server's name in front of the tool names. Its own server wins if two have the same name.

Networks do not get them by themselves, because each task may choose its servers. Hand them out where you build the network:

```ruby
RobotLab::ACP.run(name: "team") do |session|
  servers = RobotLab::ACP::McpServers.configs(session.mcp_servers)
  coder   = RobotLab.build(name: "coder", mcp: servers)
  # ...
end
```
