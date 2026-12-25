#!/usr/bin/env ruby
# frozen_string_literal: true

# A small terminal in place of the editor. Reviews the ship/ folder, or yours:
#
#   bundle exec ruby examples/run 04_captain_nitpick [folder] [--auto]
#
# --auto answers the questions itself and leaves after the review.
# Ctrl-C stops the captain in the middle of a sentence.

require_relative '../common_config'
require 'fileutils'
require 'io/wait'
require 'json'
require 'net/http'
require 'tmpdir'

MODEL   = ENV.fetch('ACP_DEMO_MODEL', 'qwen4-35b-a3b-mlx')
SERVER  = ENV.fetch('LMS_API_BASE', 'http://localhost:1234/v1')
CONTEXT = 32_768 # LM Studio's default can be too small for a few source files
AUTO    = ARGV.delete('--auto')

def paint(code, text) = "\e[#{code}m#{text}\e[0m"

def models
  JSON.parse(Net::HTTP.get(URI.join(SERVER, '/api/v0/models'))).fetch('data')
rescue SystemCallError, SocketError
  abort "LM Studio does not answer at #{SERVER}. Start it with: lms server start"
end

def load_model
  model = models.find { |entry| entry['id'] == MODEL } or abort "#{MODEL} is not in LM Studio."
  return if model['state'] == 'loaded'

  puts paint(2, "Waking the captain (loading #{MODEL}, this can take a minute)...")
  system('lms', 'load', MODEL, '-c', CONTEXT.to_s, '-y', out: File::NULL) or abort "Could not load #{MODEL}."
end

# Reads an answer to a dialog. Gives up when the turn is cancelled, or it
# would swallow what the user types next.
#
# @return [String, nil]
def read_answer(turn = Turn.current)
  nil until turn.cancelled || $stdin.wait_readable(0.1)
  $stdin.gets unless turn.cancelled
end

# The prompt being answered.
Turn = Struct.new(:cancelled) do
  class << self
    attr_accessor :current
  end
end

# Asks for one of the choices, by number.
#
# @return [String, nil] nil when there is no answer
def pick(title, choices, auto: choices.first)
  puts "\n#{paint(33, title)}"
  choices.each_with_index { |choice, index| puts "  #{index + 1}. #{choice}" }
  return auto.tap { puts paint(2, "  -> #{auto}") } if AUTO

  loop do
    print '  number> '
    line   = read_answer or return
    number = line.to_i
    return choices[number - 1] if number.between?(1, choices.size)
  end
end

FORM = lambda do |request|
  choices = request.requested_schema.properties['answer'].enum
  if choices
    choice = pick(request.message, choices, auto: choices.last)
    next choice && { answer: choice }
  end

  puts "\n#{paint(33, request.message)}"
  print '  > '
  answer = AUTO ? 'Aye, captain' : read_answer&.chomp
  answer && { answer: }
end

PERMISSION = lambda do |request|
  name = pick("May the captain do this? #{request.tool_call.title}", request.options.map(&:name))
  request.options.find { |option| option.name == name } || :reject
end

SHOW = lambda do |update, _session|
  case update
  when SimpleAcp::V1::SessionUpdate::AgentMessageChunk then print update.content.text
  when SimpleAcp::V1::SessionUpdate::AgentThoughtChunk then print paint(2, update.content.text)
  when SimpleAcp::V1::SessionUpdate::ToolCall          then puts "\n#{paint(36, "[#{update.kind}] #{update.title}")}"
  end
end

def say(session, text)
  puts "\n#{paint(32, "you> #{text}")}" if AUTO
  turn   = Turn.current = Turn.new(false)
  asking = Thread.new { session.prompt(text) }
  begin
    reply = asking.value
  rescue Interrupt
    turn.cancelled = true
    session.cancel
    reply = asking.value
  end
  puts "\n#{paint(2, "(#{reply.stop_reason})")}"
rescue SimpleAcp::Error => e
  puts paint(31, e.message)
end

def chat(session)
  say(session, 'Review this ship, captain!')
  return if AUTO

  loop do
    print "\n#{paint(32, 'you> ')}"
    text = $stdin.gets&.strip
    break if text.nil? || %w[exit quit].include?(text)

    say(session, text) unless text.empty?
  end
end

$stdout.sync = true
load_model

Dir.mktmpdir('captain') do |copy|
  FileUtils.cp_r("#{__dir__}/ship/.", copy)
  folder = File.expand_path(ARGV.first || copy)

  Demo.editor(__dir__, on_update: SHOW, elicitation: FORM, permission: PERMISSION) do |client|
    puts paint(1, "#{client.agent_info.title} comes aboard #{ARGV.first ? folder : 'the good ship Legacy'}")
    chat(client.new_session(cwd: folder))
  end

  roast = File.join(folder, 'ROAST.md')
  puts paint(2, "ROAST.md: #{File.size(roast)} bytes") if File.exist?(roast)
end
