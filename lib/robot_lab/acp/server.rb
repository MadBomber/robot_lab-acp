# frozen_string_literal: true

module RobotLab
  module ACP
    # Thin builder that registers RobotLab robots and networks as ACP agents
    # and delegates to SimpleAcp::Server::Base for HTTP serving.
    #
    # @example Basic usage
    #   server = RobotLab::ACP::Server.new
    #   server.add_robot(my_robot)
    #   server.run(port: 9292)
    #
    # @example Interactive robot
    #   server = RobotLab::ACP::Server.new(interactive: :acp_tool)
    #   server.add_robot(my_robot)
    #   server.run(port: 9292)
    #
    # @example Rack/Rails mount
    #   map "/agents" do
    #     run RobotLab::ACP::Server.new.add_robot(my_robot).to_app
    #   end
    class Server
      def initialize(storage: nil, interactive: :none, **options)
        @interactive = interactive
        @acp_server  = SimpleAcp::Server::Base.new(storage: storage)
      end

      # Register a robot as an ACP agent.
      #
      # @param robot [RobotLab::Robot]
      # @param name [String, nil] overrides robot.name
      # @param description [String, nil] overrides robot.description
      # @return [self] for chaining
      def add_robot(robot, name: nil, description: nil)
        agent_name = dns_label(name || robot.name)
        agent_desc = description || robot.description || agent_name
        adapter    = RobotAdapter.new(robot, interactive: @interactive)

        @acp_server.agent(agent_name, description: agent_desc) do |context|
          adapter.call(context)
        end
        self
      end

      # Register a network as a single ACP agent (non-interactive).
      #
      # @param network [RobotLab::Network]
      # @param name [String] required — networks have no implicit name for ACP
      # @param description [String, nil]
      # @return [self] for chaining
      def add_network(network, name:, description: nil)
        if @interactive != :none
          raise ArgumentError,
                "NetworkAdapter only supports interactive: :none in v1. " \
                "Wrap individual robots with RobotAdapter for interactive flows."
        end

        agent_name = dns_label(name)
        adapter    = NetworkAdapter.new(network, interactive: :none)

        @acp_server.agent(agent_name, description: description || agent_name) do |context|
          adapter.call(context)
        end
        self
      end

      # Start the Falcon HTTP server.
      def run(port: 8000, host: "0.0.0.0", **options)
        @acp_server.run(port: port, host: host, **options)
      end

      # Return the underlying Rack app for embedding in other servers.
      def to_app
        @acp_server.to_app
      end

      # Direct access to the underlying SimpleAcp::Server::Base for advanced use.
      def acp_server
        @acp_server
      end

      private

      # Convert a Ruby-style name to RFC 1123 DNS label format.
      # Underscores become hyphens; characters outside [a-z0-9-] are dropped.
      def dns_label(name)
        name.to_s.downcase.gsub("_", "-").gsub(/[^a-z0-9-]/, "").gsub(/\A-+|-+\z/, "")
      end
    end
  end
end
