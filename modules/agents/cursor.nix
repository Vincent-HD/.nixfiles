{ inputs, ... }:
{
  config.flake.modules.homeManager.agentCursor =
    {
      pkgs,
      lib,
      ...
    }:
    let
      executorPackage = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.executor;

      # Cursor connects once to Executor; its upstream MCP catalog is shared.
      cursorMcpServers = {
        executor = {
          command = lib.getExe executorPackage;
          args = [ "mcp" ];
        };
      };
    in
    {
      home.file = {
        # Cursor Agent reads this global path, unlike its VS Code-profile MCP file.
        ".cursor/mcp.json".source = (pkgs.formats.json { }).generate "cursor-mcp.json" {
          mcpServers = cursorMcpServers;
        };
      };

      xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        # Cursor's Linux sandbox requires AppArmor support, which this host does not provide.
        "cursor/cli-config.json".text = builtins.toJSON {
          approvalMode = "allowlist";
          sandbox.mode = "disabled";
          version = 1;
        };
      };
    };
}
