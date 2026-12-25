#!/usr/bin/env ruby
# frozen_string_literal: true

# A robot in an editor. Every conversation gets a robot of its own.

require_relative '../common_config'

RobotLab::ACP.run(name: 'greeter', title: 'Greeter') do |session|
  Demo.robot(name: 'greeter', system_prompt: "Be brief. The project is in #{session.cwd}.") do |messages, emit|
    prompts = messages.count { |message| message.role == :user }
    words   = "Prompt #{prompts} was: #{Demo.question(messages)}".split(/(?<= )/)
    words.each do |word|
      emit.call(word)
      sleep 0.05
    end
    words.join
  end
end
