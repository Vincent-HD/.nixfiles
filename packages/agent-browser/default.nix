{
  fetchurl,
  lib,
  stdenvNoCC,
  packageUpdater,
}:

let
  # Release binary suffix and hash for each supported platform.
  artifacts = {
    "aarch64-darwin" = {
      suffix = "darwin-arm64";
      hash = "sha256-LQZvGNcV736J61vUAmzSombpUyyeHc0H/gGL34cYP8c=";
    };
    "x86_64-darwin" = {
      suffix = "darwin-x64";
      hash = "sha256-i+39Ff/IIvFx6oNSctKvsFJEiey/EgTqTVLYyNzxfns=";
    };
    "x86_64-linux" = {
      suffix = "linux-x64";
      hash = "sha256-AqghKxHEWAfup3zuTdPNOU9bdXQQbTt/nSifwjuTRgM=";
    };
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "agent-browser";
  version = "0.45.1";

  src = finalAttrs.passthru.sources.${stdenvNoCC.hostPlatform.system};

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/agent-browser"
    runHook postInstall
  '';

  passthru = {
    # Every platform's fetch, so one host can refresh all hashes.
    sources = lib.mapAttrs (
      _system: artifact:
      fetchurl {
        url = "https://github.com/vercel-labs/agent-browser/releases/download/v${finalAttrs.version}/agent-browser-${artifact.suffix}";
        hash = artifact.hash;
      }
    ) artifacts;
    updateScript = packageUpdater.script {
      attr = "agent-browser";
      file = ./default.nix;
      nixUpdateArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "Fast native browser automation CLI for AI agents";
    homepage = "https://github.com/vercel-labs/agent-browser";
    changelog = "https://github.com/vercel-labs/agent-browser/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    mainProgram = "agent-browser";
    platforms = builtins.attrNames artifacts;
  };
})
