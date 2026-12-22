{ config, ... }:
{
  # NixOS: login session that runs VODKA alone in gamescope, so Niri, DMS and the desktop
  # applications leave their VRAM to the game. Closing VODKA returns to the greeter.
  config.flake.modules.nixos.vodkaSession =
    { lib, pkgs, ... }:
    let
      vodkaSession = pkgs.writeShellApplication {
        name = "vodka-session";
        runtimeInputs = [ pkgs.systemd ];
        text = ''
          # The vodka wrapper starts the game directly when it already runs inside gamescope.
          export VODKA_GAMESCOPE_SESSION=1
          # A previous desktop session must not redirect gamescope to its nested backend.
          unset DISPLAY WAYLAND_DISPLAY
          exec systemd-cat --identifier=vodka-session \
            gamescope --backend drm \
            --output-width 3440 --output-height 1440 \
            --nested-width 2560 --nested-height 1440 \
            --nested-refresh 165 --scaler fit \
            -- /etc/profiles/per-user/${config.flake.username}/bin/vodka --play
        '';
      };
      sessionPackage =
        (pkgs.writeTextDir "share/wayland-sessions/vodka.desktop" ''
          [Desktop Entry]
          Name=VODKA
          Comment=Play through VODKA without a desktop
          Exec=${lib.getExe vodkaSession}
          Type=Application
        '').overrideAttrs
          { passthru.providedSessions = [ "vodka" ]; };
    in
    {
      services.displayManager.sessionPackages = [ sessionPackage ];
    };
}
