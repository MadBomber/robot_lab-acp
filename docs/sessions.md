# Sessions, cancelling and limits

## A robot for each conversation

Pass a block. It gets the ACP session, and `session.cwd` is the project folder. Conversations then run side by side and share nothing.

The agent does not change its working directory. Give `session.cwd` to tools that need it.

## One robot for everything

```ruby
RobotLab::ACP.run(robot)
```

One robot or network then serves all conversations. Each keeps its own message history, but:

- they take turns: a prompt waits until the others are answered
- they share the robot's memory
- the robot stays connected to its MCP servers when a conversation is closed

## Cancelling

The editor gets its answer at once. The robot stops at the next chunk from the model, or when the tool it is running returns. If that takes more than 10 seconds its thread is killed.

So a tool that is already running may still finish its work after the user pressed stop. The next prompt waits for it.

In a network, robots that have not started do not start.

## How a turn ends

| What happened | Stop reason |
|---|---|
| The robot answered | `end_turn` |
| The model reached its output limit | `max_tokens` |
| The provider filtered the answer | `refusal` |
| More tool rounds than `max_tool_rounds` | `max_turn_requests` |
| The user cancelled | `cancelled` |
| Anything else failed | an error with its message |

A network does not fail when one of its robots does. The error becomes that robot's answer, as always in robot_lab.

## Not supported

- **Reopening old conversations.** Histories live as long as the program.
- **Streaming in networks.** The plan shows progress, and the last robot's answer comes in one piece.
- **Modes, config options and slash commands.** Add them to the agent that `RobotLab::ACP.agent` returns, with simple_acp's handlers.
- **Robots driving other ACP agents.** This gem is only the agent's side.
