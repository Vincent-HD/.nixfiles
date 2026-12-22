{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  dbus,
  libGL,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  pipewire,
  wayland,
  packageUpdater,
}:

let
  # Release archive hash for each Linux platform.
  artifacts = {
    "x86_64-linux" = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-5cMPEJWXjAYW91mg7WC5wmoYR4jw1Ln3Xfo32OcpUQA=";
    };
    "aarch64-linux" = {
      target = "aarch64-unknown-linux-gnu";
      hash = "sha256-ml9X2cQkaMyWiDpP7bE86xgfKq/ez2bhI8LBtbWDIjw=";
    };
  };

  # Libraries loaded with dlopen at runtime, by Spotifast or the Soloist player it downloads.
  runtimeLibraries = [
    dbus
    libGL
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    libxrender
    pipewire
    wayland
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "spotifast";
  version = "0.18.0";

  src = finalAttrs.passthru.sources.${stdenv.hostPlatform.system};

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    pipewire
  ];

  dontBuild = true;

  # Leave out spotifast-portable.txt: it makes Spotifast keep its data next to the binary.
  installPhase = ''
    runHook preInstall
    install -Dm755 spotifast "$out/bin/spotifast"
    install -Dm644 packaging/applications/spotifast.desktop "$out/share/applications/spotifast.desktop"
    install -Dm644 packaging/icons/spotifast.svg "$out/share/icons/hicolor/scalable/apps/spotifast.svg"
    runHook postInstall
  '';

  # Soloist only uses PipeWire when it finds client.conf; without it the equalizer and
  # visualizers get no audio.
  postFixup = ''
    wrapProgram "$out/bin/spotifast" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibraries} \
      --set-default PIPEWIRE_CONFIG_DIR ${pipewire}/share/pipewire
  '';

  passthru = {
    # Every platform's fetch, so one host can refresh all hashes.
    sources = lib.mapAttrs (
      _system: artifact:
      fetchurl {
        url = "https://github.com/crmne/spotifast/releases/download/v${finalAttrs.version}/spotifast-v${finalAttrs.version}-${artifact.target}.tar.gz";
        hash = artifact.hash;
      }
    ) artifacts;
    updateScript = packageUpdater.script {
      attr = "spotifast";
      file = ./default.nix;
      nixUpdateArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "Fast native Spotify client with local playback and Spotify Connect (prebuilt release binary)";
    homepage = "https://spotifast.rocks";
    changelog = "https://github.com/crmne/spotifast/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "spotifast";
    platforms = builtins.attrNames artifacts;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
