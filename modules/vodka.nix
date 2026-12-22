{ inputs, ... }:
{
  # Home Manager: VODKA (Xbox Series compatibility layer) on Linux through its native Tauri
  # launcher, umu-run and GE-Proton, following upstream's linux/README.md.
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
      runtimePackage = flakePackages.vodka;
      launcherPackage = flakePackages.vodka-launcher;
      protonPackage = flakePackages.ge-proton;

      # Optional runtimes the launcher looks for beside itself.
      runtimeNames = [
        "dlss"
        "dlss-int8"
        "streamline"
        "mfg"
        "fsr"
        "xess"
        "SDL3.dll"
      ];

      # The launcher's own icon, copied out so the whole source tree stays out of the system closure.
      launcherIcon = pkgs.runCommand "vodka-launcher.png" { } ''
        cp ${launcherPackage.src}/launcher/src-tauri/icons/icon.png "$out"
      '';

      # Pauses VRAM-hungry desktop services until the game process exits, then restores them.
      gameMode = pkgs.writeShellApplication {
        name = "vodka-game-mode";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.procps
          pkgs.systemd
        ];
        text = builtins.readFile ./assets/vodka-game-mode.sh;
      };

      # Shadows umu-run for run.sh so only gameplay (--execute) starts inside gamescope;
      # shader preparation and dry runs keep the plain runner.
      gamescopeUmuRun = pkgs.writeShellApplication {
        name = "umu-run";
        runtimeInputs = lib.optional (cfg.gamescope.pausedServices != [ ]) pkgs.systemd;
        text = ''
          for argument in "$@"; do
            if [ "$argument" = "--execute" ] && [ -z "''${VODKA_GAMESCOPE_SESSION:-}" ]; then
              # gamescope comes from PATH so the NixOS capability wrapper is used when present.
              ${lib.optionalString (cfg.gamescope.pausedServices != [ ]) ''
                # Free the desktop's VRAM while this shell, and so the game, is alive.
                systemd-run --user --collect --quiet --unit=vodka-game-mode \
                  ${lib.getExe gameMode} "$$" ${lib.escapeShellArgs cfg.gamescope.pausedServices} || true
              ''}
              gamescope ${lib.escapeShellArgs cfg.gamescope.arguments} -- ${lib.getExe' pkgs.umu-launcher "umu-run"} "$@"
              exit 0
            fi
          done
          exec ${lib.getExe' pkgs.umu-launcher "umu-run"} "$@"
        '';
      };

      vodkaLauncher = pkgs.writeShellApplication {
        name = "vodka";
        # The gamescope shim must precede umu-launcher so run.sh finds it first.
        runtimeInputs = lib.optional cfg.gamescope.enable gamescopeUmuRun ++ [
          pkgs.bash
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.umu-launcher
          pkgs.vulkan-tools
        ];
        runtimeEnv = {
          LARP_GAME_EXE = cfg.gameExecutable;
        }
        // cfg.environment;
        text = ''
          runtime=${runtimePackage}
          launcher=${launcherPackage}/libexec/vodka-launcher
          app="''${XDG_DATA_HOME:-$HOME/.local/share}/vodka/app"
          stamp="$app/.nix-release"

          # The launcher requires real files for itself, vodka.exe, shader-replace/ and linux/,
          # all in one writable directory, so copy each release there once.
          # Also recopy when a required file was replaced by a link, which the launcher rejects.
          if [ "$(cat "$stamp" 2>/dev/null || true)" != "$runtime $launcher" ] \
            || [ -L "$app/vodka.exe" ] || [ -L "$app/shader-replace" ] || [ -L "$app/linux" ] \
            || [ -L "$app/linux/run.sh" ] || [ -L "$app/linux/setup.sh" ] || [ -L "$app/linux/common.sh" ]; then
            mkdir -p "$app"
            for entry in "$runtime"/*; do
              rm -rf "''${app:?}/''${entry##*/}"
              cp -r --no-preserve=mode,ownership "$entry" "$app/"
            done
            install -m 755 "$launcher" "$app/vodka-launcher"
            printf '%s\n' "$runtime $launcher" > "$stamp"
          fi

          ${lib.optionalString (cfg.runtimesDirectory != null) ''
            # Reuse the DLSS, Streamline and other runtimes already downloaded on Windows.
            for name in ${lib.escapeShellArgs runtimeNames}; do
              source=${lib.escapeShellArg cfg.runtimesDirectory}/$name
              if [ -e "$source" ] && { [ -L "$app/$name" ] || [ ! -e "$app/$name" ]; }; then
                ln -sfnT "$source" "$app/$name"
              fi
            done
          ''}

          # Prefer the pinned GE-Proton; an exported PROTONPATH still wins.
          export PROTONPATH="''${PROTONPATH:-${protonPackage}}"

          exec ${launcherPackage}/bin/vodka-launcher-env "$app/vodka-launcher" "$@"
        '';
      };
    in
    {
      options.custom.vodka = {
        gameExecutable = lib.mkOption {
          type = lib.types.str;
          description = "Absolute path to game_scarlett_master.exe or the folder that contains it.";
        };

        gameIcon = lib.mkOption {
          type = lib.types.str;
          default = "applications-games";
          description = "Icon name or absolute image path for the game's application menu entry.";
        };

        runtimesDirectory = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Existing VODKA install whose dlss/, streamline/, mfg/ and similar runtimes are linked beside the launcher.";
        };

        environment = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          description = "Extra LARP_* or Proton variables inherited by the launcher and the game.";
        };

        gamescope = {
          pausedServices = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "dms.service" ];
            description = "User services stopped during gameplay to free VRAM, along with Handy, then restarted.";
          };

          enable = lib.mkEnableOption "running gameplay inside gamescope, for example to keep a 16:9 picture centred on an ultrawide monitor";

          arguments = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "gamescope arguments placed before the game command.";
          };
        };

        launcherSettings = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = ''
            Initial ~/.config/vodka/launcher-config.json, written only when the file does not exist
            so the launcher keeps ownership of later changes.
          '';
        };
      };

      config = {
        home.packages = [ vodkaLauncher ];

        # Seed the launcher configuration once; it is rewritten by the launcher afterwards.
        home.activation.vodkaLauncherConfig = lib.mkIf (cfg.launcherSettings != { }) (
          lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            vodkaConfig="${config.xdg.configHome}/vodka/launcher-config.json"
            if [ ! -e "$vodkaConfig" ]; then
              run mkdir -p "$(dirname "$vodkaConfig")"
              run install -m 644 ${pkgs.writeText "vodka-launcher-config.json" (builtins.toJSON cfg.launcherSettings)} "$vodkaConfig"
            fi
          ''
        );

        # Two application menu entries: one starts gameplay directly, the other opens the launcher.
        xdg.desktopEntries.gta6 = {
          name = "Grand Theft Auto VI";
          comment = "Play through VODKA";
          exec = "vodka --play";
          icon = cfg.gameIcon;
          terminal = false;
          categories = [ "Game" ];
          settings.Keywords = "gta;gta6;gta 6;vodka;";
        };
        xdg.desktopEntries.vodka = {
          name = "VODKA Launcher";
          comment = "Configure the VODKA compatibility layer";
          exec = "vodka";
          icon = "${launcherIcon}";
          terminal = false;
          categories = [ "Game" ];
          settings.Keywords = "gta;gta6;settings;";
        };
      };
    };
}
