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
          # saves and settings.ini, reuses its downloaded runtimes, and starts from the Windows
          # launcher's options (C:\Games\VODKA\launcher-config.json) for a like-for-like comparison.
          custom.vodka = {
            gameExecutable = "/mnt/windows/Games/GTA6.Xbox.v1.0.2.1-DUMP-FROM-MYXBOX/game_scarlett_master.exe";
            runtimesDirectory = "/mnt/windows/Games/VODKA";
            environment = {
              # Expose DXVK-NVAPI so DLSS, Reflex and Streamline reach the NVIDIA driver.
              PROTON_ENABLE_NVAPI = "1";
              LARP_LINUX_DATA = "/mnt/windows/Games/VODKA/data";
              # VODKA caps shader compile workers at 8 on 32 GiB of RAM; 12 also uses the
              # 5800X's SMT threads while leaving headroom for ~1.5 GiB per worker.
              LARP_PIPELINE_WORKERS = "12";
              # Have vkd3d-proton log the faulting allocation when the GPU device is removed.
              VKD3D_CONFIG = "pipeline_library_app_cache,fault";
              VKD3D_DEBUG = "err";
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
              # No pins: inherit settings.ini like Windows (Linux otherwise pins frame generation off).
              linux = {
                runner = "proton";
                pins = { };
              };
              launch = {
                # Series S while chasing the NVIDIA 620 device removals (upstream #1203, #1050).
                console = "series-s";
                resolution = "3440x1440";
                skipIntro = true;
                streamBudget = null;
                # Allow the whole 12 GiB card; the system's lower budget still applies.
                cardBudget = 12288;
                keptMipsMb = null;
                ultimateEdition = true;
                viceCityPack = true;
                dlssPreset = "default";
                dlssInt8 = "auto-performance";
                rt = "hardware";
                mipBias = null;
                subrenderWorkers = 8;
                lazyPipelines = false;
                prepareMode = "full";
                perfOverlay = false;
                hidePipelineBanner = false;
                autoMinimize = true;
                gameLanguage = "auto";
                ultrawide = true;
                disableNativeMods = false;
                allowTearing = true;
                vsync = false;
                asyncCompute = true;
                weatherFix = false;
                rainFix = false;
                gpuCrashDiagnostics = true;
                dsInput = "auto";
                dsTriggers = true;
                dsTriggerStrength = "strong";
                dsLightbar = "dynamic";
                dsHaptics = true;
                dstorageCacheGb = null;
                useMfgUnlocker = true;
                mfgUnlocker = "";
              };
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
