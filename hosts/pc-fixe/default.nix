{ inputs, config, ... }:
let
  nixos = config.flake.modules.nixos;
  hm = config.flake.modules.homeManager;
  username = config.flake.username;
in
{
  config.flake.nixosConfigurations."pc-fixe" = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      # ── System-level modules ──────────────────────────────
      nixos.pcFixeConfiguration
      nixos.niri
      nixos.dms
      nixos.graphics
      nixos.sound
      nixos.bluetooth
      nixos.wifiAudioStreaming
      nixos.memoryPressure
      nixos.coding
      nixos.agentCodex
      nixos.portless
      nixos.printing
      nixos.gparted
      nixos.duxFiles
      nixos.windowsMounts
      nixos.fonts
      nixos.sunshine
      nixos.spotifast
      nixos.gaming
      nixos.lsfgVk
      nixos.gamingOptimization
      nixos.deskflow
      nixos.localSend
      nixos.androidPhone
      nixos.tailscale
      nixos.ps5Streamer

      # ── Home Manager integration ─────────────────────────
      inputs.home-manager.nixosModules.home-manager
      {
        # Restrict Spotify Connect discovery and pairing to the wired home network.
        custom.spotifast.lan = {
          interface = "enp4s0";
          ipv4Subnet = "192.168.1.0/24";
        };

        # PS5 reaches the stream interceptor over the wired home network.
        custom.ps5Streamer.interface = "enp4s0";

        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        # When HM tries to overwrite a file it did not create (created by 3rd party software)
        # we indicate to HM to rename the old file to ".hm-backup" first, then install the managed one.
        home-manager.backupFileExtension = "hm-backup";
        home-manager.users.${username} = {
          imports = [
            #hm.plasma
            hm.cursorPointer
            hm.niri
            hm.graphics
            hm.dms
            hm.easyeffects
            hm.dankmail
            hm.tokitoki
            hm.coding
            hm.agentCommon
            hm.agentSkills
            hm.agentClaude
            hm.agentOpencode
            hm.agentCursor
            hm.agentCodex
            hm.agentT3Code
            hm.agentVscode
            hm.executor
            hm.plannotator
            hm.commandLine
            hm.comma
            hm.direnv
            hm.lazydocker
            hm.equibop
            hm.browser
            hm.duxFiles
            hm.spotifast
            hm.vicinae
            hm.bitwarden
            hm.curseforge
            hm.craftApps
            hm.libreoffice
            hm.kdenlive
            hm.openPencil
            hm.work
            hm.kdeConnect
            hm.deskflow
            hm.localSend
            hm.handy
            hm.androidPhone
            hm.wifiAudioStreaming
            hm.ghostty
            hm.tuyau
            hm.pengvin
          ];

          # Run the title dump straight from the Windows partition.
          custom.pengvin.gameDirectory = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX";

          home.packages = [ inputs.self.packages.x86_64-linux.crosspipe ];

          custom.niri.audioBinds = {
            volumeUpKey = "XF86AudioRaiseVolume";
            volumeDownKey = "XF86AudioLowerVolume";
            muteKey = "XF86AudioMute";
          };

          custom.niri.mediaBinds = {
            playPauseKey = "XF86AudioPlay";
            stopKey = "XF86AudioStop";
            previousKey = "XF86AudioPrev";
            nextKey = "XF86AudioNext";
          };

          home.username = username;
          home.homeDirectory = "/home/${username}";
          home.stateVersion = "25.11";
        };
      }
    ];
  };
}
