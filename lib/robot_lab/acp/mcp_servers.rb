# frozen_string_literal: true

module RobotLab
  module ACP
    # The MCP servers an editor passes along with a session, as robot_lab
    # config hashes.
    module McpServers
      module_function

      # The +mcp:+ option for a run: the robot's own servers and the editor's.
      # A robot's own server wins over one of the editor's with its name.
      #
      # @param robot [RobotLab::Robot]
      # @param session [SimpleAcp::Agent::Session]
      # @return [Symbol, Array]
      def for_run(robot, session)
        editor = configs(session.mcp_servers)
        return :inherit if editor.empty?

        (own(robot) + editor).uniq { |spec| RobotLab::MCP.name_of(spec) }
      end

      # Useful to give them to the robots of a network when it is built.
      #
      # @param servers [Array<SimpleAcp::V1::McpServer>, nil]
      # @return [Array<Hash>]
      def configs(servers) = Array(servers).filter_map { |server| config(server) }

      # Tool names get the server's name as a prefix, because two tools with
      # one name would stop the run and the user cannot rename them.
      #
      # @return [Hash, nil] nil for a transport robot_lab does not have
      def config(server)
        transport = server.respond_to?(:command) ? stdio(server) : http(server)
        return unless transport

        name = server.name
        { name:, transport:, prefix: name.gsub(/[^A-Za-z0-9_-]/, '_') }
      end

      def stdio(server)
        { type: 'stdio', command: server.command, args: server.args.to_a, env: pairs(server.env) }
      end

      def http(server)
        { type: 'http', url: server.url, headers: pairs(server.headers) } if server.type.to_s == 'http'
      end

      # :reek:UncommunicativeMethodName
      def pairs(list) = Array(list).to_h { |item| [item.name, item.value] }

      def own(robot)
        servers = RobotLab::ToolConfig.resolve_mcp(robot.mcp_config, parent_value: RobotLab.config.mcp)
        servers.reject { |server| RobotLab::ToolConfig.none_value?(server) }
      end
    end
  end
end
