#!/usr/bin/env ruby
# frozen_string_literal: true

# A network in an editor, which shows its tasks as a plan.

require_relative '../common_config'

RobotLab::ACP.run(name: 'newsroom', title: 'Newsroom') do
  writer = Demo.robot(name: 'writer', system_prompt: 'Write one paragraph.') do |messages, _emit|
    sleep 0.3
    "a draft about #{Demo.question(messages)}"
  end
  editor = Demo.robot(name: 'editor', system_prompt: 'Shorten the text.') do |messages, _emit|
    sleep 0.3
    "Edited: #{Demo.question(messages)}"
  end

  RobotLab.create_network(name: 'newsroom') do
    task :write, writer, depends_on: :none
    task :edit, editor, depends_on: [:write]
  end
end
