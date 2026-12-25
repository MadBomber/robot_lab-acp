# frozen_string_literal: true

module RobotLab
  module ACP
    # Puts a robot's questions to the user of the editor.
    #
    # A question becomes a form if the editor has forms. If not, one with
    # choices becomes a permission request with a button for each, which every
    # editor has.
    class Questions
      # What the model is told when there is no way to ask in the middle of a turn.
      ASK_IN_REPLY = 'The user cannot answer while you are working. Ask your question in your reply and stop there; ' \
                     'the answer comes with the next message.'
      DECLINED    = 'The user declined to answer.'
      NO_QUESTION = 'Error: question is missing.'

      # @param turn [SimpleAcp::Agent::Turn]
      def initialize(turn)
        @turn = turn
      end

      # Answers RobotLab::AskUser.
      #
      # @param args [Hash] what the model passed: question, choices, default
      # @return [String] the answer, or what to tell the model instead
      def ask_user(args)
        question, choices, default = args.transform_keys(&:to_s).values_at('question', 'choices', 'default')
        return NO_QUESTION if question.to_s.empty?

        choices = Array(choices).map(&:to_s)
        return choose(question, choices) || default || DECLINED if !forms? && choices.any?
        return ASK_IN_REPLY unless forms?

        ask_in_form(question, choices, default)
      end

      # Answers a RubyLLM::Question: from an MCP server, or a tool's own #ask.
      #
      # @param question [RubyLLM::Question]
      # @return [Hash, true, nil] the values, true for a page to visit, nil to decline
      def answer(question)
        message = question.message.to_s
        return visit(message, question.url) if question.url?

        fields = question.fields
        forms? ? answer_in_form(message, fields) : answer_with_buttons(message, fields)
      rescue SimpleAcp::Cancelled
        nil
      end

      private

      def forms? = @turn.session.client.supports?(:elicitation, :form)

      def ask_in_form(question, choices, default)
        property = { type: :string, enum: (choices if choices.any?), default: default }.compact
        answers  = @turn.ask(question, answer: property, required: default ? [] : %w[answer])
        return DECLINED unless answers

        given = answers['answer'].to_s
        given.empty? ? default.to_s : given
      end

      # @return [String, nil] the chosen one
      def choose(question, choices)
        options = choices.each_with_index.map { |name, index| { option_id: index.to_s, name:, kind: :allow_once } }
        ask_with_buttons(question, options)&.name
      end

      def visit(message, url)
        options = [{ option_id: 'open', name: 'Continue', kind: :allow_once },
                   { option_id: 'decline', name: 'Decline', kind: :reject_once }]
        chosen = ask_with_buttons([message, url].join("\n"), options)
        true if chosen&.option_id == 'open'
      end

      # :reek:FeatureEnvy -- a tool call is what carries the buttons.
      def ask_with_buttons(title, options)
        call   = @turn.tool_call(title, kind: :other)
        chosen = call.ask_permission(options:).option
        call.complete(chosen&.name)
        chosen
      end

      def answer_in_form(message, fields)
        answers = @turn.ask(message, required: fields.select(&:required?).map(&:name), **properties(fields)) or return

        lists = fields.select { |field| free_list?(field) }.map { |field| field.name.to_s }
        answers.to_h { |name, value| [name, lists.include?(name) ? value.to_s.split(',').map(&:strip) : value] }
      end

      # Buttons can answer one field with choices, and nothing else.
      # :reek:FeatureEnvy -- describes a field in the editor's terms.
      def answer_with_buttons(message, fields)
        field   = fields.first
        choices = field&.choices
        return unless fields.one? && choices && field.type != 'array'

        titles = field.choice_titles.to_h
        chosen = choose(message, choices.map { |choice| titles.fetch(choice, choice).to_s })
        { field.name => titles.invert.fetch(chosen, chosen) } if chosen
      end

      def properties(fields) = fields.to_h { |field| [field.name, property(field)] }

      # ACP has no field for a list without choices, so it is typed as text.
      def free_list?(field) = field.type == 'array' && !field.choices

      # :reek:FeatureEnvy -- describes a field in the form's terms.
      def property(field)
        if free_list?(field)
          return { type: :string, title: field.title,
description: "#{field.description} (separate with commas)".strip }.compact
        end

        { type: field.type, title: field.title, description: field.description,
          default: field.default, **options(field) }.compact
      end

      # :reek:FeatureEnvy -- describes a field in the form's terms.
      def options(field)
        choices = field.choices
        return {} unless choices
        return { items: { type: :string, enum: choices } } if field.type == 'array'

        { one_of: field.choice_titles.map { |value, title| { const: value, title: title.to_s } } }
      end
    end
  end
end
