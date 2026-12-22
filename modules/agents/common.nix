{ ... }:
{
  config.flake.modules.homeManager.agentCommon =
    {
      lib,
      config,
      ...
    }:
    let
      skillFiles = lib.mapAttrs' (
        name: source:
        lib.nameValuePair ".agents/skills/${name}" {
          source = source;
        }
      ) config.custom.agentSetup.skills;

      # Keep long shared guidance in Markdown; this module only wires it into each client.
      commonAgentInstructions = builtins.readFile ./assets/common-agent-instructions.md;
    in
    {
      options.custom.agentSetup.skills = lib.mkOption {
        type = lib.types.attrsOf (lib.types.either lib.types.path lib.types.str);
        default = { };
        description = ''
          Agent Skills installed once under the cross-client ~/.agents/skills standard.
          Codex, Cursor, and OpenCode discover this location natively; VS Code
          is configured to use it by agentVscode. agentClaude exposes the same
          sources through Claude's native personal skill directory.
        '';
      };

      config = {
        home = {
          file = skillFiles // {
            # Keep the complete shared guidance available to every AGENTS-aware client.
            "AGENTS.md".text = commonAgentInstructions;

            # Codex reads its own global instructions path.
            ".codex/AGENTS.md".text = commonAgentInstructions;
          };
        };
      };
    };
}
