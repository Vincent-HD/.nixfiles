{ inputs, ... }:
{
  # Home Manager side: Vicinae launcher
  config.flake.modules.homeManager.vicinae =
    { pkgs, ... }:
    {
      programs.vicinae = {
        enable = true;
        package = pkgs.vicinae;
        systemd.enable = true;
        systemd.autoStart = true;
        # Ask T3 Code from the launcher through the t3 CLI.
        extensions = [
          inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.vicinae-t3-code
        ];
        # Keep settings.json writable from the GUI; the keys below load as overrides on top of it.
        mutableSettings = true;
        # Root-search text that matches nothing can be sent to Ask T3, ahead of file search.
        settings.fallbacks = [
          "@vincent/t3-code:ask-t3"
          "files:search"
        ];
      };
    };
}
