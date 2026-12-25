# frozen_string_literal: true

require 'securerandom'

# Puts a script in place of the language model of a real robot, so that
# everything around the model runs for real: streaming, the tool loop,
# approvals, questions, cancellation.
#
#   ScriptedModel.install(robot) do |messages, emit|
#     emit.call('Hello')          # streams a chunk
#     'Hello'                     # the whole answer, or call('tool', args)
#   end
module ScriptedModel
  Call   = Data.define(:name, :args)
  Finish = Data.define(:text, :reason)

  module_function

  def call(name, **args) = Call.new(name, args)
  def finish(text, reason) = Finish.new(text, reason)

  def install(robot, &script)
    chat = robot.chat
    chat.singleton_class.remove_method(:generate_once) if chat.singleton_methods(false).include?(:generate_once)
    chat.define_singleton_method(:generate_once) do |**, &block|
      emit = lambda do |text = nil, thinking: nil|
        raise_if_cancelled!
        thought = RubyLLM::Thinking.build(text: thinking)
        block&.call(RubyLLM::Chunk.new(role: :assistant, content: text, thinking: thought))
      end
      message = ScriptedModel.message(script.call(messages, emit))
      raise_if_cancelled!
      add_message(message)
    end
    robot
  end

  def message(answer)
    case answer
    when Call, Array
      calls = Array(answer.is_a?(Call) ? [answer] : answer).to_h do |call|
        id = "tc_#{SecureRandom.hex(4)}"
        [id, RubyLLM::ToolCall.new(id:, name: call.name, arguments: call.args.transform_keys(&:to_s))]
      end
      RubyLLM::Message.new(role: :assistant, content: '', tool_calls: calls, finish_reason: :tool_calls)
    when Finish then RubyLLM::Message.new(role: :assistant, content: answer.text, finish_reason: answer.reason)
    else RubyLLM::Message.new(role: :assistant, content: answer, finish_reason: :stop)
    end
  end
end
