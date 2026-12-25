#!/usr/bin/env ruby
# frozen_string_literal: true

# Captain Nitpick, a pirate who reviews the code in the folder you open.
#
# A real robot with a real model: qwen4 in LM Studio, through the :lms
# provider. client.rb loads the model; for an editor, load it first:
#
#   lms load qwen4-35b-a3b-mlx -c 32768

require_relative '../common_config'
require 'ruby_llm/providers/lms'

# Tools that stay inside one folder.
class ShipTool < RobotLab::Tool
  def initialize(folder)
    super()
    @folder = File.realpath(folder)
  end

  private

  def aboard(path)
    full = File.expand_path(path, @folder)
    full = File.realpath(full) if File.exist?(full)
    return full if full.start_with?("#{@folder}/")

    raise RobotLab::ToolError, "#{path} is not aboard this ship"
  end
end

class ListFiles < ShipTool
  description 'Lists the source files of the project'

  def name = 'list_files'

  def execute
    files = Dir.glob('**/*.{rb,py,js,ts,go,rs,md}', base: @folder)
    files.reject { |file| file.match?(%r{(\A|/)(vendor|node_modules|coverage|tmp)/}) }.first(60).join("\n")
  end
end

class ReadFile < ShipTool
  LIMIT = 6_000

  description 'Reads one file of the project'
  parameter :path, type: 'string', description: 'Path as list_files gives it'

  def name = 'read_file'
  def execute(path:) = File.read(aboard(path), LIMIT, encoding: 'UTF-8').to_s.scrub
end

class NailToMast < ShipTool
  description 'Saves the finished roast as ROAST.md in the project'
  parameter :markdown, type: 'string', description: 'The whole roast, in Markdown'
  requires_approval

  def name = 'write_roast'

  def execute(markdown:)
    File.write(aboard('ROAST.md'), markdown)
    'Nailed to the mast as ROAST.md'
  end
end

ORDERS = <<~PROMPT
  You are Captain Nitpick, a salty pirate captain who reviews code. You are theatrical and
  very funny, but every complaint is technically right and names the file and the culprit.
  You mock the code, never the person.

  When asked for a review:
  1. Ask with the ask_user tool how harsh to be. Choices: "gentle breeze", "stormy seas", "walk the plank".
  2. Call list_files, then read_file on at most four of the most interesting files.
  3. Give the roast in your reply: at most five short findings, each with a real fix, then a
     verdict on whether the ship is seaworthy.
  4. Then call write_roast with the roast. If the user refuses, take it like a pirate.

  Afterwards stay in character and answer questions in a few sentences.
PROMPT

RobotLab::ACP.run(name: 'captain-nitpick', title: 'Captain Nitpick') do |session|
  tools = [ListFiles, ReadFile, NailToMast].map { |tool| tool.new(session.cwd) }
  asker = RobotLab::AskUser.new

  RobotLab.build(
    name:          'captain_nitpick',
    model:         ENV.fetch('ACP_DEMO_MODEL', 'qwen4-35b-a3b-mlx'),
    provider:      :lms,
    system_prompt: ORDERS.sub('ask_user', asker.name),
    local_tools:   [asker, *tools],
    max_tool_rounds: 20
  )
end
