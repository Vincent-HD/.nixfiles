{ inputs, ... }:
{
  # Home Manager: VODKA (Xbox Series compatibility layer) launched on Linux through umu-run and GE-Proton,
  # following upstream's terminal flow in linux/README.md. Game files stay on the Windows partition.
  config.flake.modules.homeManager.vodka =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.custom.vodka;
      flakePackages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
      vodkaPackage = flakePackages.vodka;
      protonPackage = flakePackages.ge-proton;

      vodkaLauncher = pkgs.writeShellApplication {
        name = "vodka";
        runtimeInputs = [
          pkgs.bash
          pkgs.coreutils
          pkgs.findutils
          pkgs.gnugrep
          pkgs.umu-launcher
          pkgs.vulkan-tools
        ];
        runtimeEnv = {
          LARP_GAME_EXE = cfg.gameExecutable;
        }
        // cfg.environment;
        text = ''
          store=${vodkaPackage}
          app="''${XDG_DATA_HOME:-$HOME/.local/share}/vodka/app"

          # VODKA writes mods/ and ultrawide/ beside vodka.exe, so run it from a writable
          # directory whose release files are symlinks into the Nix store.
          mkdir -p "$app/linux"
          for entry in "$store"/*; do
            name=''${entry##*/}
            [ "$name" = linux ] && continue
            if [ -L "$app/$name" ] || [ ! -e "$app/$name" ]; then
              ln -sfnT "$entry" "$app/$name"
            fi
          done
          for entry in "$store"/linux/*; do
            ln -sfnT "$entry" "$app/linux/''${entry##*/}"
          done
          # Drop links left behind by entries removed in a newer release.
          find "$app" -maxdepth 2 -xtype l -delete

          # Prefer the pinned GE-Proton; an exported PROTONPATH still wins.
          export PROTONPATH="''${PROTONPATH:-${protonPackage}}"

          case "''${1:-}" in
            "")
              exec bash "$app/linux/run.sh" -- ${lib.escapeShellArgs cfg.runArguments}
              ;;
            check)
              exec bash "$app/linux/setup.sh" --check
              ;;
            prepare)
              exec bash "$app/linux/run.sh" --prepare "''${2:-full}"
              ;;
            *)
              exec bash "$app/linux/run.sh" "$@"
              ;;
          esac
        '';
      };
    in
    {
      options.custom.vodka = {
        gameExecutable = lib.mkOption {
          type = lib.types.str;
          description = "Absolute path to game_scarlett_master.exe or the folder that contains it.";
        };

        runArguments = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "--console"
            "series-s"
          ];
          description = "Options passed to `vodka.exe run` when `vodka` starts without arguments.";
        };

        environment = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          description = "Extra LARP_* or Proton variables exported for every launch.";
        };
      };

      config = {
        home.packages = [ vodkaLauncher ];

        # Start gameplay from the app launcher; logs land in ~/.cache/vodka/last-run.log.
        xdg.desktopEntries.vodka = {
          name = "VODKA";
          comment = "Play through the VODKA compatibility layer";
          exec = "vodka";
          icon = "applications-games";
          terminal = false;
          categories = [ "Game" ];
        };
      };
    };
}
