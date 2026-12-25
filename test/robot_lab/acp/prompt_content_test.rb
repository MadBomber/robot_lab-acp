# frozen_string_literal: true

require 'test_helper'

class PromptContentTest < Minitest::Test
  Content = SimpleAcp::Content

  def test_keeps_links_in_the_sentence
    prompt = content('Look at ', { type: :resource_link, name: 'a.rb', uri: 'file:///a.rb' }, ' please')

    assert_equal 'Look at [@a.rb](file:///a.rb) please', prompt.text
    assert_empty prompt.attachments
  end

  def test_puts_the_contents_of_files_after_the_text
    prompt = content('Fix ', { type: :resource, resource: { uri: 'file:///a.rb', text: 'puts 1' } })

    assert_equal "Fix [@a.rb](file:///a.rb)\n\n<context ref=\"file:///a.rb\">\nputs 1\n</context>", prompt.text
  end

  def test_attaches_images_audio_and_binary_files
    data   = ['bytes'].pack('m0')
    prompt = content({ type: :image, data:, mime_type: 'image/png' }, { type: :audio, data:, mime_type: 'audio/wav' },
                     { type: :resource, resource: { uri: 'file:///x.pdf', blob: data, mime_type: 'application/pdf' } })

    assert_equal %w[image/png audio/wav application/pdf], prompt.attachments.map(&:mime_type)
    assert_equal 'bytes', prompt.attachments.first.content
  end

  def test_attachments_reach_the_model
    bot   = scripted { |messages, _| messages.last.attachments.map(&:mime_type).join }
    agent = RobotLab::ACP.agent(bot, accepts: [:image])
    image = { type: :image, data: ['x'].pack('m0'), mime_type: 'image/png' }

    edit(agent) { |client| assert_equal 'image/png', client.new_session.prompt(['See', image]).text }
  end

  private

  def content(*items) = RobotLab::ACP::PromptContent.new(Content.wrap(items))
end
