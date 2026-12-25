#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative '../common_config'

plan = lambda do |update, _session|
  puts update.entries.map { |step| "#{step.content}: #{step.status}" }.join(', ') if update.respond_to?(:entries)
end

Demo.editor(__dir__, on_update: plan) do |client|
  puts client.new_session.prompt('harbor seals').text
end
