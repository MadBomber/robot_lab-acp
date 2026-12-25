# frozen_string_literal: true

require_relative 'lib/robot_lab/acp/version'

Gem::Specification.new do |spec|
  spec.name     = 'robot_lab-acp'
  spec.version  = RobotLab::ACP::VERSION
  spec.authors  = ['Dewayne VanHoozer']
  spec.email    = ['dvanhoozer@gmail.com']

  spec.summary     = 'Runs RobotLab robots in code editors over the Agent Client Protocol (ACP)'
  spec.description = 'Exposes RobotLab robots and networks as Agent Client Protocol agents, so that ' \
                     'editors such as Zed can talk to them. Streams replies, shows tool calls and ' \
                     'network progress, asks the user for approval and answers, and stops on cancel. ' \
                     'Built on the simple_acp gem.'
  spec.homepage = 'https://github.com/MadBomber/robot_lab-acp'
  spec.license  = 'MIT'

  spec.required_ruby_version = '>= 4.0.9'

  spec.metadata['homepage_uri']          = spec.homepage
  spec.metadata['source_code_uri']       = spec.homepage
  spec.metadata['changelog_uri']         = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['rubygems_mfa_required'] = 'true'

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) || f.start_with?(*%w[bin/ Gemfile .gitignore test/ sig/])
    end
  end

  spec.require_paths = ['lib']

  spec.add_dependency 'robot_lab', '~> 0.6', '>= 0.6.3'
  spec.add_dependency 'simple_acp', '~> 0.1', '>= 0.1.1'
end
