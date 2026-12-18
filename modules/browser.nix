{ ... }:
{
  # Home Manager side: web browser
  config.flake.modules.homeManager.browser =
    { config, pkgs, lib, ... }:
    let
      # chrome://inspect/#remote-debugging is session-only and does not survive a
      # Brave restart. Keep a localhost CDP port on every launch so Agent Browser
      # `--auto-connect` can rediscover it. nixpkgs only forwards commandLineArgs
      # on Linux; the Homebrew cask on Darwin still needs a manual inspect toggle.
      brave =
        (pkgs.brave.override {
          commandLineArgs = "--remote-debugging-port=9222 --remote-allow-origins=*";
        }).overrideAttrs
          (
            _:
            lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
              # The dmg has two top-level entries (the .app plus a " " symlink to
              # /Applications), so stdenv cannot infer a sourceRoot without sandbox.
              # Fixed upstream in nixpkgs master (aa4644ed); drop this once
              # nixpkgs-darwin is bumped past it.
              sourceRoot = "Brave Browser.app";
            }
          );
      # Brave otherwise sends external links to the last active profile.
      profilePicker = pkgs.writeShellApplication {
        name = "brave-profile-picker";
        runtimeInputs = [ config.programs.dank-material-shell.package ];
        text = ''
          if choice=$(printf '%s\n' Personal work | dms dmenu --no-custom --disable-history -p "Brave profile"); then
            case "$choice" in
              Personal) profile=Default ;;
              work) profile="Profile 1" ;;
              *) exit 1 ;;
            esac
            exec ${lib.getExe brave} --profile-directory="$profile" "$@"
          else
            result=$?
            if [[ $result == 1 ]]; then
              exit 0
            fi
            exit "$result"
          fi
        '';
      };
    in
    {
      home.packages = [
        brave
      ];

      # Cursor runs terminals inside an FHS sandbox that includes its own Google Chrome
      # and hides the host Brave desktop entry; make CLI URL openers use Brave explicitly.
      home.sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        BROWSER = lib.getExe profilePicker;
      };

      # Use the same picker for desktop links while keeping local files in Brave.
      xdg = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        desktopEntries.brave-profile-picker = {
          name = "Brave Profile Picker";
          icon = "brave-browser";
          noDisplay = true;
          exec = "${lib.getExe profilePicker} %U";
          mimeType = [
            "x-scheme-handler/http"
            "x-scheme-handler/https"
          ];
        };
        configFile."mimeapps.list".force = true;
        mimeApps.enable = true;
        mimeApps.defaultApplications = {
          "text/html" = [ "brave-browser.desktop" ];
          "application/pdf" = [ "brave-browser.desktop" ];
          "x-scheme-handler/http" = [ "brave-profile-picker.desktop" ];
          "x-scheme-handler/https" = [ "brave-profile-picker.desktop" ];
        };
      };
    };
}
