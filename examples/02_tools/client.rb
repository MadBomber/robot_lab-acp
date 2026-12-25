#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative '../common_config'

# An editor shows the user a dialog; here the answers are fixed.
form = lambda do |request|
  puts "  question: #{request.message} -> try-redis"
  { answer: 'try-redis' }
end

permission = lambda do |answer|
  lambda do |request|
    puts "  permission: #{request.tool_call.title} -> #{answer}"
    answer
  end
end

# One that allows it, one that does not, and one from an editor without forms.
{ 'allow'    => { permission: permission[:allow], elicitation: form },
  'reject'   => { permission: permission[:reject], elicitation: form },
  'no forms' => { permission: ->(request) { puts "  buttons: #{request.options.map(&:name).join(' | ')}" or request.options.first } } }
  .each do |title, options|
  puts "\n#{title}"
  Demo.editor(__dir__, **options) do |client|
    reply = client.new_session.prompt('Clean up')
    reply.tool_calls.each_value { |call| puts "  tool: #{call[:title]} (#{call[:status]})" }
    puts "  reply: #{reply.text}"
  end
end
