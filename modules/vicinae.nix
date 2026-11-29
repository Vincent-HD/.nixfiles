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
        # Ask T3 Code from the launcher; the access token stays in the extension's password preference.
        extensions = [
          inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.vicinae-t3-code
        ];
      };
    };
}
