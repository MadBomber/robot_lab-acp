# robot_lab-acp

`robot_lab-acp` runs RobotLab robots and networks as [Agent Client Protocol](https://agentclientprotocol.com) agents, so that you can talk to them in Zed and other editors.

![An editor talks to a robot through robot_lab-acp](assets/images/overview.svg)

The editor starts your program and exchanges JSON-RPC messages with it over stdin and stdout. There is no server and no port.

!!! note "Not the Agent Communication Protocol"
    That protocol had the same initials, ran over HTTP, and has become part of A2A. See [robot_lab-a2a](https://github.com/MadBomber/robot_lab-a2a).

## ACP or A2A?

| | robot_lab-acp | robot_lab-a2a |
|---|---|---|
| Talks to | a person in an editor | other agents and programs |
| Runs as | a program the editor starts | an HTTP server |
| Asking the user | forms and buttons, during the turn | `input_required`, then another request |

## How it works

| Class | Job |
|---|---|
| `Agent` | Answers the editor's requests. A `SimpleAcp::Agent`. |
| `Conversation` | The robot or network behind one session; runs it on a thread and stops it on cancel. |
| `Run` | One prompt: streams the reply and picks the stop reason. |
| `RunHook` | Connects robot_lab's per-run hooks to the `Run`. |
| `ToolCalls` | Shows tool calls and asks for approval. |
| `Questions` | Turns questions into forms or buttons. |
| `NetworkPlan` | Shows a network's tasks as a plan. |
| `PromptContent` | Turns what the user sent into text and attachments. |
| `McpServers` | Turns the editor's MCP servers into robot_lab config. |
