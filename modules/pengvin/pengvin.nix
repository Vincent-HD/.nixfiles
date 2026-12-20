{ inputs, ... }:
{
  # Home Manager: PengVIn, the native Linux runtime for the Xbox Series title dump.
  config.flake.modules.homeManager.pengvin =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.custom.pengvin;
      pengvinPackage = inputs.pengvin.packages.${pkgs.stdenv.hostPlatform.system}.pengvin;

      # Upstream looks for the NVIDIA Vulkan manifest under /usr/share; NixOS exposes it here.
      nvidiaIcd = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";

      # Keys written into config.toml; cfg.settings wins over the defaults below.
      managedSettings = lib.recursiveUpdate (
        {
          game = cfg.gameDirectory;
        }
        // lib.optionalAttrs cfg.nvidia {
          driver.vulkan = {
            icd = nvidiaIcd;
            family = "nvidia";
          };
        }
      ) cfg.settings;

      mergeConfig = pkgs.writers.writePython3 "pengvin-merge-config" {
        libraries = [ pkgs.python3Packages.tomlkit ];
        flakeIgnore = [ "E501" ];
      } (builtins.readFile ./assets/merge-config.py);
    in
    {
      options.custom.pengvin = {
        gameDirectory = lib.mkOption {
          type = lib.types.str;
          description = "Folder holding game_scarlett_master.exe and shaders.rpf.";
        };

        nvidia = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Run on the host NVIDIA Vulkan driver instead of a patched RADV.";
        };

        settings = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = ''
            Extra keys merged into ~/.config/PengVIn/config.toml on every activation. Keys not
            listed here stay owned by the launcher.
          '';
        };
      };

      config = {
        home.packages = [ pengvinPackage ];

        # Keep the Nix-managed keys in the launcher-owned config without replacing the file.
        home.activation.pengvinConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${mergeConfig} \
            "${config.xdg.configHome}/PengVIn/config.toml" \
            ${pkgs.writeText "pengvin-settings.json" (builtins.toJSON managedSettings)}
        '';

        # Open the launcher; its Play button starts the title.
        xdg.desktopEntries.pengvin = {
          name = "PengVIn";
          comment = "Play the Xbox Series title natively on Linux";
          exec = "${lib.getExe pengvinPackage} gui";
          icon = "${inputs.pengvin}/assets/logo-light.svg";
          terminal = false;
          categories = [ "Game" ];
        };
      };
    };
}
