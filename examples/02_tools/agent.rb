#!/usr/bin/env ruby
# frozen_string_literal: true

# A robot that asks the user a question, and permission to use a tool.

require_relative '../common_config'

class DeleteBranch < RobotLab::Tool
  description 'Deletes a git branch'
  parameter :branch, type: 'string', description: 'The branch'
  requires_approval

  def name = 'delete_branch'

  # Only pretends to.
  def execute(branch:) = "Deleted #{branch}"
end

RobotLab::ACP.run(name: 'janitor', title: 'Janitor') do
  ask_user = RobotLab::AskUser.new

  Demo.robot(name: 'janitor', local_tools: [ask_user, DeleteBranch.new],
             system_prompt: 'Ask which branch to delete, then delete it.') do |messages, _emit|
    answer = Demo.result(messages)
    if answer.nil?
      ScriptedModel.call(ask_user.name, question: 'Which branch?', choices: %w[old-login try-redis])
    elsif %w[old-login try-redis].include?(answer)
      ScriptedModel.call('delete_branch', branch: answer)
    else
      "#{answer}."
    end
  end
end
