# frozen_string_literal: true

require 'stringio'

module RobotLab
  module ACP
    # What the user sent, as a robot takes it: text and attachments.
    #
    # Files the user mentions arrive as links or with their contents. A link
    # stays in the sentence where it was; contents follow after the text.
    class PromptContent
      # @param blocks [Array<SimpleAcp::V1::ContentBlock>]
      def initialize(blocks)
        @blocks = blocks
      end

      # @return [String]
      def text
        [@blocks.filter_map { |block| inline(block) }.join, *@blocks.filter_map { |block| contents(block) }].join("\n\n")
      end

      # @return [Array<RubyLLM::Attachment>]
      def attachments = @blocks.filter_map { |block| attachment(block) }

      private

      # :reek:FeatureEnvy -- reads the block it is given.
      def inline(block)
        case block
        when SimpleAcp::V1::ContentBlock::Text         then block.text
        when SimpleAcp::V1::ContentBlock::ResourceLink then "[@#{block.name}](#{block.uri})"
        when SimpleAcp::V1::ContentBlock::Resource     then "[@#{File.basename(block.resource.uri)}](#{block.resource.uri})"
        end
      end

      # :reek:FeatureEnvy -- reads the block it is given.
      def contents(block)
        return unless block.is_a?(SimpleAcp::V1::ContentBlock::Resource)

        resource = block.resource
        "<context ref=\"#{resource.uri}\">\n#{resource.text}\n</context>" if text?(resource)
      end

      # :reek:FeatureEnvy -- reads the block it is given.
      def attachment(block)
        case block
        when SimpleAcp::V1::ContentBlock::Image then attach(block.data, block.mime_type, 'image')
        when SimpleAcp::V1::ContentBlock::Audio then attach(block.data, block.mime_type, 'audio')
        when SimpleAcp::V1::ContentBlock::Resource
          resource = block.resource
          attach(resource.blob, resource.mime_type, File.basename(resource.uri)) unless text?(resource)
        end
      end

      def text?(resource) = resource.respond_to?(:text)

      def attach(data, mime_type, filename)
        RubyLLM::Attachment.new(StringIO.new(data.unpack1('m')), filename:, mime_type:)
      end
    end
  end
end
