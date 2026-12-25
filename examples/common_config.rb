# frozen_string_literal: true

# Loaded by every example. Puts the gem's lib/ on the path, so that the
# examples run from a checkout.

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
require 'robot_lab/acp'
require_relative 'scripted_model'

module Demo
  module_function

  # Builds a robot. The block plays the language model, so the demos are free
  # and always do the same. To use a real one, set ACP_DEMO_MODEL, and
  # ACP_DEMO_PROVIDER if RubyLLM cannot tell the provider from the model.
  def robot(name:, **, &script)
    model = ENV.fetch('ACP_DEMO_MODEL', nil)
    return RobotLab.build(name:, model:, provider: ENV['ACP_DEMO_PROVIDER']&.to_sym, **) if model

    ScriptedModel.install(RobotLab.build(name:, model: 'gpt-5-mini', **), &script)
  end

  # Starts an example's agent and connects to it, as an editor does.
  def editor(folder, **)
    client = SimpleAcp.connect(RbConfig.ruby, File.join(folder, 'agent.rb'), **)
    yield client
  ensure
    client&.close
  end

  def question(messages) = messages.rfind { |message| message.role == :user }.content
  def result(messages) = messages.last.role == :tool ? messages.last.content : nil
end
