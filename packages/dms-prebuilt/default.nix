{
  lib,
  stdenv,
  fetchurl,
  installShellFiles,
  makeWrapper,
  patchelf,
  packageUpdater,
  dmsFlake,
}:
let
  version = "2.2.1";
  revision = "52f8e6d44ec9b71078787df55e31fa548709e003";
  # Release archive and hash for each supported platform.
  artifacts = {
    "x86_64-linux" = {
      asset = "dms-full-amd64.tar.gz";
      hash = "sha256-BKymg2XwEpiRr00PWMRIZFnOix+OU0JbBPgwrIZaBk0=";
    };
    "aarch64-linux" = {
      asset = "dms-full-arm64.tar.gz";
      hash = "sha256-i0nsePhZ7ZTL3yH/8jzn6eeZGEzivgOZTk9uRqk9W4M=";
    };
  };
  # Every platform's fetch, so one host can refresh all hashes.
  sources = lib.mapAttrs (
    _system: artifact:
    fetchurl {
      url = "https://github.com/duxlabs-dev/dux-shell/releases/download/v${version}/${artifact.asset}";
      hash = artifact.hash;
    }
  ) artifacts;
  upstream = dmsFlake.packages.${stdenv.hostPlatform.system}.dms-shell;
  # The release CLI loads Quickshell from this library instead of embedding it like the Nix build does.
  qtRuntime =
    (dmsFlake.lib.buildDmsPkgs dmsFlake.inputs.nixpkgs.legacyPackages.${stdenv.hostPlatform.system})
    .dux-qt-runtime;
in
upstream.overrideAttrs (previous: {
  # Preserve upstream QML, wrappers, completions and PAM wiring; replace only its Go build.
  version = version;
  src = sources.${stdenv.hostPlatform.system};
  dontUnpack = true;
  nativeBuildInputs = [
    installShellFiles
    makeWrapper
    patchelf
  ];
  goModules = null;
  configurePhase = "true";
  buildPhase = "true";
  doCheck = false;
  # Preserve the CLI's embedded resources; installPhase only sets its ELF interpreter.
  dontStrip = true;
  dontPatchELF = true;
  installPhase = ''
    runHook preInstall
    if [ "${dmsFlake.rev or ""}" != "${revision}" ]; then
      echo "DMS release and flake input differ; update them together with 'nix run .#update-pins -- --only dms-prebuilt'" >&2
      exit 1
    fi
    mkdir -p "$out/bin"
    tar -xzf "$src" -O ./bin/dms > "$out/bin/dms"
    chmod +x "$out/bin/dms"
    patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" "$out/bin/dms"
    # The CLI searches ../lib/<executable name>, and wrapProgram renames it to .dms-wrapped.
    mkdir -p "$out/lib/.dms-wrapped"
    ln -s "${qtRuntime}/lib/libdux-qt-runtime.so.0" "$out/lib/.dms-wrapped/"
    runHook postInstall
  '';
  passthru = (previous.passthru or { }) // {
    sources = sources;
    # The release must match the `dms` flake input (QML and modules); see post-update.ts.
    updateScript = packageUpdater.script {
      attr = "dms-prebuilt";
      file = ./default.nix;
      nixUpdateArgs = [ "--use-github-releases" ];
      postUpdate = ./post-update.ts;
    };
  };
})
