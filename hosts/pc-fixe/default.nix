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
            hm.vodka
          ];

          home.packages = [ inputs.self.packages.x86_64-linux.crosspipe ];

          # VODKA plays the Xbox dump kept on the Windows partition, shares the Windows install's
          # saves and settings.ini, reuses its downloaded runtimes, and mirrors the launch options
          # the Windows launcher derives from its launcher-config.json, for a like-for-like comparison.
          custom.vodka = {
            gameExecutable = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/game_scarlett_master.exe";
            runArguments = [
              "--console"
              "series-x"
              "--"
              "-skipToIIS"
            ];
            environment = {
              # Expose DXVK-NVAPI so DLSS, Reflex and Streamline reach the NVIDIA driver.
              PROTON_ENABLE_NVAPI = "1";
              LARP_LINUX_DATA = "/mnt/windows/Games/VODKA/data";
              LARP_DLSS_PATH = "/mnt/windows/Games/VODKA/dlss";
              LARP_STREAMLINE_DIR = "/mnt/windows/Games/VODKA/streamline";
              LARP_MFG_UNLOCKER = "/mnt/windows/Games/VODKA/mfg/MFGUnlocker.dll";
              LARP_DLSS_INT8 = "auto-performance";
              LARP_DLSS_INT8_DIR = "/mnt/windows/Games/VODKA/dlss-int8";
              LARP_MNK_BINDINGS = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/bindings.ini";
              LARP_RESOLUTION = "3440x1440";
              LARP_ULTRAWIDE = "1";
              LARP_RT = "hardware";
              LARP_SUBRENDER_WORKERS = "8";
              LARP_LAZY_PIPELINES = "0";
              LARP_PERF_OVERLAY = "0";
              LARP_DS_TRIGGER_STRENGTH = "strong";
              LARP_OVERLAY_THEME = "ember";
              # Ultimate Edition and Vice City pack entitlements.
              LARP_OWNED = "9PN4LLBR8RCH,9PLVSSH8849X";
              LARP_LOG = "info";
            };
          };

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
