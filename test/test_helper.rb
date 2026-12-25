# frozen_string_literal: true

require 'bundler/setup'
require 'simplecov'
SimpleCov.start do
  add_filter '/test/'
  add_filter '/vendor/'
  enable_coverage :branch
  minimum_coverage line: 95, branch: 75
end

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'robot_lab/acp'
require 'simple_acp/testing'
require 'tmpdir'
require 'logger'
require_relative '../examples/scripted_model'

require 'minitest/autorun'
require 'minitest/reporters'

# rubocop:disable Style/FileOpen, Style/GlobalStdStream, Layout/LineLength
$stdout = File.open('test_output.txt', 'w').tap { |f| f.sync = true }

class TerminalSummaryReporter < Minitest::Reporters::BaseReporter
  def report
    super
    ok    = failures.zero? && errors.zero?
    badge = ok ? "\e[32mPASS\e[0m" : "\e[31mFAIL\e[0m"
    STDOUT.puts "[#{badge}] #{count} tests, #{failures} failures, #{errors} errors, #{skips} skips (#{format('%.2f', total_time)}s) — see test_output.txt"
    STDOUT.flush
  end
end
# rubocop:enable Style/FileOpen, Style/GlobalStdStream, Layout/LineLength

Minitest::Reporters.use! [
  Minitest::Reporters::DefaultReporter.new(color: false, slow_count: 5),
  TerminalSummaryReporter.new
]

RobotLab.config.logger = Logger.new(IO::NULL) if RobotLab.config.respond_to?(:logger=)

module AcpHelpers
  # A real robot whose model is the block.
  def scripted(name = 'helper', **, &)
    ScriptedModel.install(RobotLab.build(name:, model: 'gpt-5-mini', **), &)
  end

  # Connects an in-process editor to an agent for the block.
  def edit(agent, **, &) = SimpleAcp::Testing.connect(agent, **, &)

  # Prompts a new agent once.
  def ask(runnable, prompt = 'hi', **)
    edit(RobotLab::ACP.agent(runnable), **) { |client| return client.new_session.prompt(prompt) }
  end

  def last_user(messages) = messages.rfind { |message| message.role == :user }.content

  # A model that calls a tool, then answers with what the tool said.
  def calls_then_reports(name, **args)
    lambda do |messages, _emit|
      messages.last.role == :tool ? "Result: #{messages.last.content}" : ScriptedModel.call(name, **args)
    end
  end
end

class Minitest::Test
  include AcpHelpers
end
