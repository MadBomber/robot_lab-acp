# frozen_string_literal: true

require 'test_helper'

class QuestionsTest < Minitest::Test
  # Asks for several values at once, as MCP servers do.
  class Survey < RubyLLM::Tool
    description 'Asks for several values'
    def name = 'survey'

    def execute
      answers = ask('Deploy?') do
        string :target, enum: %w[staging live]
        integer :count
        array :tags, of: :string
      end
      answers ? "got #{answers.sort.to_h}" : 'declined'
    end
  end

  class Visit < RubyLLM::Tool
    description 'Sends the user to a page'
    def name = 'visit'
    def execute = ask('Sign in', url: 'https://example.com/login') ? 'visited' : 'stayed'
  end

  def test_asks_in_a_form
    asked = nil
    form  = lambda do |request|
      asked = request
      { answer: 'blue' }
    end
    reply = ask(asker(question: 'Which color?', choices: %w[red blue]), elicitation: form)

    assert_equal 'Result: blue', reply.text
    assert_equal 'Which color?', asked.message
    assert_equal %w[red blue], asked.requested_schema.properties['answer'].enum
    assert_empty reply.tool_calls, 'the form is enough'
  end

  def test_an_empty_answer_takes_the_default
    assert_equal('Result: red', ask(asker(question: 'Color?', default: 'red'), elicitation: ->(_) { {} }).text)
  end

  def test_the_user_may_decline
    assert_equal('Result: The user declined to answer.', ask(asker(question: 'Color?'), elicitation: ->(_) {}).text)
  end

  def test_offers_buttons_when_the_editor_has_no_forms
    names  = nil
    second = lambda do |request|
      names = request.options.map(&:name)
      '1'
    end
    reply = ask(asker(question: 'Which color?', choices: %w[red blue]), permission: second)

    assert_equal 'Result: blue', reply.text
    assert_equal %w[red blue], names
    assert_equal 'Which color?', reply.tool_calls.values.first[:title]
  end

  def test_an_open_question_without_forms_is_left_to_the_reply
    assert_match(/Ask your question in your reply/, ask(asker(question: 'What is your name?')).text)
  end

  def test_a_question_without_words_is_the_models_mistake
    assert_match(/question is missing/, ask(asker(choices: %w[a b]), elicitation: ->(_) { flunk }).text)
  end

  def test_answers_several_fields_in_a_form
    form = ->(_) { { target: 'live', count: 2, tags: 'a, b' } }

    text = ask(caller_of(Survey.new), elicitation: form).text

    assert_match(/target.*live/, text)
    assert_match(/"a", "b"/, text)
    assert_equal 'Result: declined', ask(caller_of(Survey.new), elicitation: ->(_) {}).text.lines.first.chomp
  end

  def test_several_fields_are_declined_without_forms
    assert_match(/declined/, ask(caller_of(Survey.new), permission: :allow).text)
  end

  def test_asks_before_a_page_is_visited
    assert_equal 'Result: visited', ask(caller_of(Visit.new), permission: ->(_) { 'open' }).text
    assert_match(/stayed/, ask(caller_of(Visit.new), permission: :reject).text)
  end

  private

  def asker(**args)
    tool = RobotLab::AskUser.new
    scripted(local_tools: [tool], &calls_then_reports(tool.name, **args))
  end

  def caller_of(tool) = scripted(local_tools: [tool], &calls_then_reports(tool.name))
end
