#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative '../common_config'

show = ->(update, _session) { print update.content.text if update.respond_to?(:content) }

Demo.editor(__dir__, on_update: show) do |client|
  puts "Connected to #{client.agent_info.title}"
  first  = client.new_session
  second = client.new_session

  { 'Hello there' => first, 'And again' => first, 'Another conversation' => second }.each do |prompt, session|
    puts "\n> #{prompt}"
    session.prompt(prompt)
  end

  puts "\n\n> A prompt that is cancelled"
  prompt = Thread.new { first.prompt('A prompt that is cancelled') }
  sleep 0.12
  first.cancel
  puts "\n(#{prompt.value.stop_reason})"
end
