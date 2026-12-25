# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

First version, built on simple_acp. It serves the Agent *Client* Protocol. The earlier
gem of this name served the Agent Communication Protocol; robot_lab-a2a replaced that one.

### Added

- `RobotLab::ACP.run` and `RobotLab::ACP.agent`: run a robot or network as an ACP agent, with
  a new one for each conversation (a block) or one for all of them.
- Streamed replies and thinking, stop reasons, and errors the user can read.
- Tool calls of every kind shown in the editor, with approval for `requires_approval` tools.
- `RobotLab::AskUser`, `RubyLLM::Tool#ask` and MCP input requests answered by forms or buttons.
- A network's tasks shown as a plan.
- The editor's MCP servers offered to single robots.
- Mentioned files, and images and audio with `accepts:`.
- Cancelling, which leaves the conversation usable.
