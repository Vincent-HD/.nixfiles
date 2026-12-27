{ inputs, ... }:
{
  # NixOS system service: Vibepollo, a Sunshine/Apollo fork that streams this host to Moonlight clients.
  config.flake.modules.nixos.vibepollo =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      vibepollo = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.vibepollo;
    in
    {
      environment.systemPackages = [ vibepollo ];

      # CAP_SYS_NICE lets the EGL capture context run at high GPU priority. Vibepollo refuses to start
      # with only one of these two capabilities, and drops CAP_SYS_ADMIN itself for wlroots capture.
      security.wrappers.vibepollo = {
        owner = "root";
        group = "root";
        capabilities = "cap_sys_admin,cap_sys_nice+p";
        source = lib.getExe vibepollo;
      };

      # Virtual keyboard, mouse, and gamepads; uhid backs the DualShock 4 and DualSense emulation.
      hardware.uinput.enable = true;
      boot.kernelModules = [ "uhid" ];
      services.udev.packages = [ vibepollo ];

      # Upstream's machine-wide service only accepts Plasma and Hyprland sessions, so run the host inside
      # the Niri session. Settings, pairings, and applications live in ~/.config/vibepollo.
      systemd.user.services.vibepollo = {
        description = "Self-hosted game stream host for Moonlight";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        wants = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        startLimitIntervalSec = 500;
        startLimitBurst = 5;
        # Keep the session PATH so streamed applications such as Steam can be launched.
        environment.PATH = lib.mkForce null;
        serviceConfig = {
          # Capture Niri through wlroots screencopy. If a package update breaks native NVENC on this
          # path, encoder=nvenc_legacy selects the FFmpeg NVENC backend instead.
          ExecStart = "${config.security.wrapperDir}/vibepollo capture=wlr";
          Restart = "on-failure";
          RestartSec = "5s";
        };
      };

      # Advertise the host to Moonlight clients on the local network.
      services.avahi = {
        enable = true;
        settings.publish = {
          disable-publishing = false;
          disable-user-service-publishing = false;
          publish-addresses = true;
        };
      };

      # Keep Vibepollo reachable through the private Tailscale interface only.
      networking.firewall.interfaces.tailscale0 = {
        allowedTCPPorts = [
          47984
          47989
          47990
          48010
        ];
        allowedUDPPorts = [
          47998
          47999
          48000
          48002
          48010
        ];
      };
    };
}
