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
      nixos.vodkaSession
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
          # saves and settings.ini, reuses its downloaded runtimes, and starts from the Windows
          # launcher's options (C:\Games\VODKA\launcher-config.json) for a like-for-like comparison.
          custom.vodka = {
            gameExecutable = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/game_scarlett_master.exe";
            # The dump's own artwork, read from the game folder rather than copied into this repository.
            gameIcon = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/xbs_logo_480.png";
            runtimesDirectory = "/mnt/windows/Games/VODKA";
            environment = {
              # Expose DXVK-NVAPI so DLSS, Reflex and Streamline reach the NVIDIA driver.
              PROTON_ENABLE_NVAPI = "1";
              LARP_LINUX_DATA = "/mnt/windows/Games/VODKA/data";
              # VODKA caps shader compile workers at 8 on 32 GiB of RAM; 12 also uses the
              # 5800X's SMT threads while leaving headroom for ~1.5 GiB per worker.
              LARP_PIPELINE_WORKERS = "12";
              # Gamescope's WSI layer fails to create swapchains on the proprietary NVIDIA driver;
              # without it the game presents through gamescope's Xwayland instead.
              ENABLE_GAMESCOPE_WSI = "0";
              # MFG-Unlocker needs Proton’s CUDA bridge to initialize DLSS frame generation.
              PROTON_NVIDIA_NVCUDA = "1";
              # Match the Windows launch script’s smaller shared texture heap.
              LARP_ALIAS_SHARE = "1";
              # Handled by the vodka-exe patch: tiled texture heaps, which upstream only allows on Windows.
              LARP_ALIAS_TILED = "force";
              # Overrides the saved 3x setting, whose test run hung the whole NVIDIA driver; 2x is stable.
              LARP_FRAME_GENERATION = "2x";
              # 30 rendered frames per second, doubled by frame generation, cap the display at 60.
              LARP_FRAME_RATE = "30";
            };
            # VODKA stretches 16:9 across the 21:9 panel under Wine; gamescope pillarboxes it instead.
            gamescope = {
              # Desktop services that hold VRAM and are not needed while playing.
              pausedServices = [
                "dms.service"
                "vicinae.service"
              ];
              enable = true;
              arguments = [
                "--nested-width"
                "2560"
                "--nested-height"
                "1440"
                "--output-width"
                "3440"
                "--output-height"
                "1440"
                "--nested-refresh"
                "165"
                "--scaler"
                "fit"
                "--fullscreen"
                "--force-grab-cursor"
              ];
            };
            launcherSettings = {
              # Blank paths follow LARP_GAME_EXE, LARP_LINUX_DATA and the bundled runtime.
              paths = {
                gameDir = "";
                larpExe = "";
                dataDir = "";
                cacheDir = "";
                bindings = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/bindings.ini";
                shaderReplace = "";
                modsDir = "";
              };
              # Share the frame generator and multiplier with Windows through settings.ini.
              linux = {
                runner = "proton";
                pins = { };
              };
              launch = {
                console = "series-x";
                resolution = "2560x1440";
                skipIntro = true;
                streamBudget = null;
                cardBudget = null;
                keptMipsMb = null;
                ultimateEdition = true;
                viceCityPack = true;
                dlssPreset = "default";
                dlssInt8 = "off";
                rt = "hardware";
                mipBias = null;
                subrenderWorkers = 0;
                lazyPipelines = false;
                prepareMode = "full";
                perfOverlay = false;
                hidePipelineBanner = false;
                autoMinimize = true;
                autoRuntimes = true;
                gameLanguage = "auto";
                ultrawide = false;
                noLetterbox = false;
                disableNativeMods = false;
                allowTearing = true;
                vsync = false;
                asyncCompute = true;
                weatherFix = false;
                rainFix = true;
                gpuCrashDiagnostics = false;
                dsInput = "auto";
                dsTriggers = true;
                dsTriggerStrength = "strong";
                dsLightbar = "dynamic";
                dsHaptics = true;
                dstorageCacheGb = null;
                useMfgUnlocker = true;
                mfgUnlocker = "";
              };
              activeProfile = "Profile 1";
              profiles = { };
              theme = {
                preset = "ember";
                colors = { };
              };
              language = "auto";
              rememberWindowState = true;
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
