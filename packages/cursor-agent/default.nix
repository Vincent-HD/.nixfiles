{
  lib,
  fetchurl,
  stdenvNoCC,
  packageUpdater,
}:

let
  # Cursor's download path segments and archive hash for each supported platform.
  artifacts = {
    "x86_64-linux" = {
      platform = "linux";
      architecture = "x64";
      hash = "sha256-r2d3DOiOIL2Scaz59y8rc0qoobTS07VXaRNYztHEY0M=";
    };
    "aarch64-linux" = {
      platform = "linux";
      architecture = "arm64";
      hash = "sha256-mgBG7PEmmz9Y4iVKwjKfJpTkDG7MGClDRZfwv4vzfDw=";
    };
    "x86_64-darwin" = {
      platform = "darwin";
      architecture = "x64";
      hash = "sha256-nxVuOmNG/wcmlKzx2Kn4sRusox+KbYj+2/HdVTd+KyE=";
    };
    "aarch64-darwin" = {
      platform = "darwin";
      architecture = "arm64";
      hash = "sha256-0rOhWHdv8ygXZyzOKOUWv5oNDlicfuN+k/9cfPbxqd0=";
    };
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "cursor-agent";
  version = "2026.12.15-99da7c2";

  # Cursor publishes one self-contained Agent CLI archive per OS/architecture.
  src = finalAttrs.passthru.sources.${stdenvNoCC.hostPlatform.system};

  sourceRoot = "dist-package";

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib/cursor-agent"
    cp -a ./. "$out/lib/cursor-agent/"
    ln -s "$out/lib/cursor-agent/cursor-agent" "$out/bin/agent"
    ln -s "$out/lib/cursor-agent/cursor-agent" "$out/bin/cursor-agent"

    runHook postInstall
  '';

  passthru = {
    # Every platform's fetch, so one host can refresh all hashes.
    sources = lib.mapAttrs (
      _system: artifact:
      fetchurl {
        url = "https://downloads.cursor.com/lab/${finalAttrs.version}/${artifact.platform}/${artifact.architecture}/agent-cli-package.tar.gz";
        hash = artifact.hash;
      }
    ) artifacts;
    # The official installer script embeds the current release path.
    updateScript = packageUpdater.script {
      attr = "cursor-agent";
      file = ./default.nix;
      latestVersion = "curl -fsS https://cursor.com/install | sed -nE 's|.*downloads\\.cursor\\.com/lab/([^/]+)/.*|\\1|p' | sed -n 1p";
    };
  };

  meta = {
    description = "Cursor's AI coding agent for the terminal";
    homepage = "https://cursor.com/docs/cli/overview";
    license = lib.licenses.unfree;
    mainProgram = "agent";
    platforms = builtins.attrNames artifacts;
  };
})
