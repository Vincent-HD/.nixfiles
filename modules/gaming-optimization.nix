{ inputs, ... }:
{
  config.flake.modules.nixos.gamingOptimization =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Import only nix-gaming's sysctl module; its optional game and Wine packages remain unused.
      imports = [ inputs.nix-gaming.nixosModules.platformOptimizations ];

      # Use the pinned overlay so the CachyOS kernel package set is exposed without replacing the
      # repository's normal nixpkgs package set.
      nixpkgs.overlays = [
        inputs.nix-cachyos-kernel.overlays.pinned
        (_final: previous: {
          # The pinned CachyOS package set predates nixpkgs' module certificates.
          # Merge certificates only when the kernel supplies them; the stock
          # kernel retains its certificate checks for every external module.
          aggregateModules =
            modules:
            (previous.aggregateModules modules).overrideAttrs (previousAttrs: {
              postBuild =
                builtins.replaceStrings
                  [
                    "cp --no-preserve=mode,ownership --remove-destination"
                    "cat >> modules.cer"
                  ]
                  [
                    "if test -f modules.cer; then\n    cp --no-preserve=mode,ownership --remove-destination"
                    "cat >> modules.cer\n    fi"
                  ]
                  previousAttrs.postBuild;
            });
        })
      ];

      # Enable the four SteamOS platform sysctls provided by nix-gaming.
      programs.steam.platformOptimizations.enable = true;

      # Use the tested x86-64-v3 CachyOS kernel as the only boot kernel. It is compatible with
      # this host's Zen 3 CPU.
      boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-cachyos-latest-x86_64-v3";

      # Select the performance power profile at every boot; it can still be changed at runtime.
      services.power-profiles-daemon.enable = true;
      systemd.services.performance-power-profile = {
        description = "Select the performance power profile";
        wantedBy = [ "graphical.target" ];
        requires = [ "power-profiles-daemon.service" ];
        after = [ "power-profiles-daemon.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${lib.getExe config.services.power-profiles-daemon.package} set performance";
        };
      };
    };
}
