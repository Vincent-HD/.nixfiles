{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_11,
  nodejs_24,
  pkg-config,
  wrapGAppsHook3,
  makeWrapper,
  bash,
  coreutils,
  xdg-utils,
  gtk3,
  webkitgtk_4_1,
  glib-networking,
  librsvg,
  openssl,
  packageUpdater,
}:
# Native Linux build of VODKA's shared Tauri launcher. Upstream stopped attaching the Linux
# archive after v0.7.3, so it is built from the same release tag as the `vodka` runtime package.
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "vodka-launcher";
  version = "0.9.0-rc.2";
  src = fetchFromGitHub {
    owner = "skuza-oss";
    repo = "vodka";
    tag = "v${finalAttrs.version}";
    hash = "sha256-xmweGCv82fOgn3NcJMI/avGwXoCnFk618bwWjMbX+Og=";
  };

  cargoRoot = "launcher/src-tauri";
  buildAndTestSubdir = "launcher/src-tauri";
  cargoHash = "sha256-nCvuhp3zZXBUMUMSyaHEuon2RMu9j9EPSuw5eRqIz0E=";

  pnpmRoot = "launcher";
  pnpmDeps = fetchPnpmDeps {
    pname = finalAttrs.pname;
    version = finalAttrs.version;
    src = finalAttrs.src;
    sourceRoot = "${finalAttrs.src.name}/launcher";
    pnpm = pnpm_11;
    fetcherVersion = 4;
    # Upstream pins a relative storeDir, which would bypass the offline store Nix provides.
    prePnpmInstall = "sed -i /^storeDir:/d pnpm-workspace.yaml";
    hash = "sha256-QR4AQMePO56+t+xaCWD0yxkmw6q8dq5xT99vMHmYnsw=";
  };

  nativeBuildInputs = [
    pkg-config
    nodejs_24
    pnpm_11
    pnpmConfigHook
    wrapGAppsHook3
    makeWrapper
  ];
  buildInputs = [
    gtk3
    webkitgtk_4_1
    glib-networking
    librsvg
    openssl
  ];

  # NixOS has no /bin/bash or /usr/bin tools; point the Linux adapter at store paths.
  postPatch = ''
    sed -i /^storeDir:/d launcher/pnpm-workspace.yaml
    substituteInPlace launcher/src-tauri/src/platform/linux/paths.rs \
      --replace-fail 'Command::new("/usr/bin/realpath")' 'Command::new("${coreutils}/bin/realpath")' \
      --replace-fail 'let mut cmd = Command::new("/bin/bash");' 'let mut cmd = Command::new("${lib.getExe bash}");'
    substituteInPlace launcher/src-tauri/src/platform/linux/desktop.rs \
      --replace-fail '"/usr/bin/xdg-open"' '"${xdg-utils}/bin/xdg-open"'
    substituteInPlace launcher/src-tauri/src/platform/linux/hardware.rs \
      --replace-fail '"/usr/bin/nvidia-smi"' '"/run/current-system/sw/bin/nvidia-smi"'
  '';

  # Embed the release identity the launcher reports, as linux/build-native.sh does.
  env = {
    VODKA_BUILD_ID = "v${finalAttrs.version}-nix";
    VODKA_SOURCE_COMMIT = "v${finalAttrs.version}";
  };

  # The Tauri binary embeds the Vite build from launcher/dist at compile time.
  preBuild = ''
    pnpm --dir launcher build
  '';

  # Upstream's tests spawn shells and a display; the release workflow runs them.
  doCheck = false;

  # The launcher locates vodka.exe and linux/ beside its own executable, so the binary is
  # copied next to the runtime at launch. bin/vodka-launcher-env only carries the GTK and
  # WebKit environment and runs whichever launcher path it is given.
  dontWrapGApps = true;
  postInstall = ''
    mkdir -p "$out/libexec"
    mv "$out/bin/larp-launcher" "$out/libexec/vodka-launcher"
  '';
  postFixup = ''
    makeWrapper ${coreutils}/bin/env "$out/bin/vodka-launcher-env" "''${gappsWrapperArgs[@]}"
  '';

  passthru.updateScript = packageUpdater.script {
    attr = "vodka-launcher";
    file = ./default.nix;
    nixUpdateArgs = [ "--use-github-releases" ];
  };

  meta = {
    description = "VODKA desktop launcher for Proton or Wine";
    homepage = "https://github.com/skuza-oss/vodka";
    license = lib.licenses.gpl3Plus;
    platforms = [ "x86_64-linux" ];
  };
})
