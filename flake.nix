{
  description = "Vincent's NixOS, nix-darwin, and Home Manager configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # nix-darwin master requires the matching nixpkgs-unstable branch. Keep this separate from
    # the NixOS host's nixos-unstable package set.
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    flake-parts.url = "github:hercules-ci/flake-parts";

    import-tree.url = "github:vic/import-tree";

    # Upstream nix-update drives every pinned package update (packages/package-updater);
    # nixpkgs' release can lag behind flake-evaluation fixes.
    nix-update = {
      url = "github:Mic92/nix-update";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Remote Agent Skills remain reproducible through flake.lock; agentSkills
    # links only the explicitly selected upstream skill directories.
    context7-skills = {
      url = "github:upstash/context7";
      flake = false;
    };

    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };

    humanlayer-skills = {
      url = "github:humanlayer/skills";
      flake = false;
    };

    # The Effect v4 skill is renamed to effect-program-design in skills.nix.
    kitlangton-skills = {
      url = "github:kitlangton/skills";
      flake = false;
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-darwin = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # Cursor's Linux agent-loop crash was fixed upstream in 3.19.13.
    code-cursor-nix.url = "github:jacopone/code-cursor-nix";

    # The platform module is used without importing nix-gaming's optional game packages.
    nix-gaming = {
      url = "github:fufexan/nix-gaming";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Keep this input on its release branch and do not follow its nixpkgs input: its README
    # requires the exact nixpkgs revision used for its prebuilt kernel cache.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jjui = {
      url = "github:idursun/jjui";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    herdr = {
      url = "github:ogulcancelik/herdr/v0.7.3";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankMaterialShell stable branch; Home Manager provides the per-user shell,
    # settings, Niri integration, and reproducible plugin sources.
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DankCalendar provides the official dcal package and Home Manager module.
    dankcalendar = {
      url = "github:AvengeMedia/dankcalendar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DMS's greetd login screen, currently the 1.6 release line.
    dank-greeter = {
      url = "github:AvengeMedia/dank-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pinned screen capture toolbar: photo and GPU-backed video recording from
    # the DMS bar. Keep the plugin source in the flake lock instead of installing
    # it imperatively through the DMS registry.
    screen-capture-toolbar = {
      url = "github:JDKamalakar/DMS-ScreenCapture_Toolbar/2b923cc95faa36876d790df6fc1ed575388e966d";
      flake = false;
    };

    # Quick Capture provides the annotated screenshot workflow and a DankBar
    # widget. The pinned revision is kept declarative so activation does not
    # depend on a mutable plugin registry checkout.
    quick-capture = {
      url = "github:hthienloc/dms-quick-capture/d9e4475404e29223fd68d60feadf2eab810d098e";
      flake = false;
    };

    # First-party DMS plugins, including Dank Actions used for the EasyEffects
    # toggle that used to be a local Noctalia-style widget.
    dms-plugins = {
      url = "github:AvengeMedia/dms-plugins/3ad0e7845b62a9aca56f7959dd086b2a85655079";
      flake = false;
    };

    # Pinned to the last v4 (Quickshell-based) revision. Noctalia v5 is a fresh
    # rewrite with a TOML config format and is still alpha; keep it out of
    # `nix flake update` until we intentionally migrate.
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell/272cd91408b5ff6e329e6397eed042fe422069e7";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Tokitoki usage analytics CLI and Home Manager module.
    tokitoki = {
      url = "github:astahmer/tokitoki";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Keep Z Code on the exact reviewed fork commit; its Nix package reuses this flake's pkgs.
    z-code = {
      url = "github:Vincent-HD/zcode/1bf3543395f598c44795477a47c3660cc9bf109d";
      flake = false;
    };

    # tuyau: declarative PipeWire patchbay. Provides the graph editor, the CLI, and the Home
    # Manager module that runs `tuyau watch` to keep saved links and virtual devices applied.
    tuyau = {
      url = "github:Vincent-HD/tuyau";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # PengVIn: native Linux runtime for the Xbox Series title dump. Upstream publishes only over
    # Radicle; its seed node serves the repository over Git HTTP, so `nix flake update` follows main.
    pengvin = {
      url = "git+https://iris.radicle.network/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inputs = inputs; } {
      imports = [
        inputs.flake-parts.flakeModules.modules
        inputs.home-manager.flakeModules.home-manager
        inputs.nix-darwin.flakeModules.default
        (inputs.import-tree ./modules)
        (inputs.import-tree ./hosts)
      ];
    };
}
