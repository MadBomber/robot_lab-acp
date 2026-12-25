# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this gem does

Runs RobotLab robots and networks as Agent **Client** Protocol agents (editor to agent, JSON-RPC over stdio), on top of `simple_acp`. It has nothing to do with the old Agent Communication Protocol.

## Commands

```bash
rake test                                    # all tests
ruby -Ilib -Itest test/robot_lab/acp/run_test.rb  # one file (exits non-zero: the coverage gate counts all of lib)
asgard quality                               # all quality gates
bundle exec ruby examples/run 02_tools       # a demo, no model needed
```

## How a prompt runs

`Agent#prompt` → `Conversation#answer` starts a worker thread and waits for its outcome or a cancel → `Run#call` runs the robot with `RunHook` as a per-run hook.

Things that are not obvious:

- **Per-run hooks** (`hooks:`) are how the gem sees tool calls. They reach robots in a network and every kind of tool, and nothing has to be removed afterwards. They are classes, so `RunHook.for(run)` makes one per run. Tool arguments in them have String keys.
- **AskUser** is answered in the hook: `around_tool` sets `tool_result` and does not yield.
- **`@on_tool_approval` and `@on_input_request`** are set on the robot with `instance_variable_set` during a run and restored after it, because core takes them only in the constructor.
- **Cancel** uses `Chat#cancel` on the robots that are running, never on idle ones, since the flag would stop their next run. `clear_cancel` removes one that is left over. The thread is killed only after `Conversation::CANCEL_GRACE`.
- **Cancelled inside a hook** must become `RubyLLM::CancelledError`, which makes the chat close its open tool calls. In an approval handler it must become `false`.
- **`close_unfinished_tool_calls`** after every run: a tool that raised or was killed leaves a history the next prompt would refuse.
- A network never raises; core turns a robot's error into its answer. So `finish` checks for the cancel again.

## Tests

`examples/scripted_model.rb` replaces only `Chat#generate_once`, so tests use real robots, the real tool loop, and a real ACP client in the same process (`SimpleAcp::Testing`). No model is called.
