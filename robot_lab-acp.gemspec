# frozen_string_literal: true

require_relative "lib/robot_lab/acp/version"

Gem::Specification.new do |spec|
  spec.name     = "robot_lab-acp"
  spec.version  = RobotLab::ACP::VERSION
  spec.authors  = ["Dewayne VanHoozer"]
  spec.email    = ["dvanhoozer@gmail.com"]

  spec.summary     = "ACP (Agent Communication Protocol) adapter for RobotLab"
  spec.description = "Exposes RobotLab robots and networks as ACP agents over HTTP+SSE. " \
                     "Supports sync, async, and streaming execution modes. Bridges " \
                     "RobotLab's AskUser tool to ACP's await/resume protocol for " \
                     "interactive multi-turn flows without a terminal dependency."
  spec.homepage = "https://github.com/MadBomber/robot_lab-acp"
  spec.license  = "MIT"

  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"]          = spec.homepage
  spec.metadata["source_code_uri"]       = spec.homepage
  spec.metadata["changelog_uri"]         = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore test/ sig/])
    end
  end

  spec.require_paths = ["lib"]

  spec.add_dependency "robot_lab"
  spec.add_dependency "simple_acp"
end
