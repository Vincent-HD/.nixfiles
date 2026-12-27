{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchurl,
  runCommand,
  autoPatchelfHook,
  cmake,
  ninja,
  pkg-config,
  python3,
  shaderc,
  wayland-scanner,
  avahi,
  boost,
  curl,
  glib,
  libcap,
  libdrm,
  libevdev,
  libgbm,
  libglvnd,
  libopus,
  libpulseaudio,
  libva,
  libx11,
  libxcb,
  libxfixes,
  libxi,
  libxrandr,
  libxtst,
  miniupnpc,
  nlohmann_json,
  numactl,
  openssl,
  pipewire,
  sqlite,
  vulkan-loader,
  wayland,
  zlib,
  cudaPackages,
  packageUpdater,
}:
let
  # Prebuilt FFmpeg pinned by the release's cmake/dependencies/ffmpeg-release.cmake (see post-update.ts).
  ffmpegPin = lib.importJSON ./ffmpeg.json;
  ffmpegArchive = fetchurl {
    url = "https://github.com/${ffmpegPin.repository}/releases/download/${ffmpegPin.tag}/Linux-x86_64-ffmpeg.tar.gz";
    sha256 = ffmpegPin.sha256;
  };
  ffmpegPrebuilt = runCommand "vibepollo-ffmpeg-${ffmpegPin.tag}" { } ''
    mkdir -p "$out"
    tar -xzf ${ffmpegArchive} -C "$out" --strip-components=1
  '';
in
# Host binary, NVENC/CUDA encoding, and web UI only. Upstream's machine service, KWin bridge, and
# virtual-display kernel driver need Plasma or Hyprland, so they are left out of this Niri build.
cudaPackages.backendStdenv.mkDerivation (finalAttrs: {
  pname = "vibepollo";
  version = "2.18.9";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "Nonary";
    repo = "Vibepollo";
    tag = finalAttrs.version;
    hash = "sha256-RBJYHLc40wxmJeUe92aXXdI7Ei8Xm8eNzN68nCgCgzM=";
    fetchSubmodules = true;
  };

  # README.md explains each fix below and how to check whether upstream still needs it.
  patches = [
    # Accept the ambient capabilities set by NixOS security wrappers; only the permitted set must match.
    ./nixos-wrapper-capabilities.patch
    # Let PyroWave compile without TrueHDR. Fixed upstream after 2.18.9; drop it once it stops applying.
    ./pyrowave-without-truehdr.patch
    # Let the native NVENC backend encode wlroots capture, which upstream only wires up for KMS.
    ./native-nvenc-wlroots.patch
  ];

  postPatch = ''
    # The FFmpeg pin must be the one this release was built against.
    grep -qF '${ffmpegPin.sha256}' cmake/dependencies/ffmpeg-release.cmake

    # The web UI is built separately, and the pacman, DKMS, and systemd packaging is not used.
    echo 'add_custom_target(web_ui)' > cmake/targets/web.cmake
    substituteInPlace CMakeLists.txt \
      --replace-fail 'include(''${CMAKE_MODULE_PATH}/packaging/common.cmake)' ""

    # Upstream only looks for NVML in FHS library directories.
    substituteInPlace src/platform/linux/host_stats.cpp \
      --replace-fail '"/usr/lib/libnvidia-ml.so.1"' '"/run/opengl-driver/lib/libnvidia-ml.so.1"'

    # Use the nixpkgs Boost, whose system component is header-only, instead of FetchContent.
    sed -i -E \
      -e 's/set\(BOOST_VERSION "[^"]*"\)/set(BOOST_VERSION "${boost.version}")/' \
      -e '/^        system$/d' \
      cmake/dependencies/Boost_Sunshine.cmake
    echo 'set(FETCH_CONTENT_BOOST_USED TRUE)' >> cmake/dependencies/Boost_Sunshine.cmake
  '';

  nativeBuildInputs = [
    autoPatchelfHook
    cmake
    cudaPackages.cuda_nvcc
    (lib.getDev cudaPackages.cuda_cudart)
    ninja
    pkg-config
    (python3.withPackages (pythonPackages: [
      pythonPackages.jinja2
      pythonPackages.setuptools
    ]))
    shaderc
    wayland-scanner
  ];

  buildInputs = [
    avahi
    boost
    cudaPackages.cuda_cudart
    curl
    glib
    libcap
    libdrm
    libevdev
    libgbm
    libopus
    libpulseaudio
    libva
    libx11
    libxcb
    libxfixes
    libxi
    libxrandr
    libxtst
    miniupnpc
    nlohmann_json
    numactl
    openssl
    pipewire
    sqlite
    vulkan-loader
    wayland
    zlib
  ];

  # Libraries opened with dlopen at runtime.
  runtimeDependencies = [
    avahi
    libgbm
    libglvnd
    libxcb
    libxrandr
  ];

  # NVENC, CUDA, and NVML come from the running system's driver.
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  cmakeFlags = [
    "-Wno-dev"
    (lib.cmakeBool "BOOST_USE_STATIC" false)
    (lib.cmakeBool "BUILD_DOCS" false)
    (lib.cmakeBool "BUILD_TESTS" false)
    (lib.cmakeBool "GLAD_SKIP_PIP_INSTALL" true)
    (lib.cmakeBool "SUNSHINE_ENABLE_KWIN" false)
    # TrueHDR downloads an NVIDIA wheel and only serves HDR streams, which wlroots capture cannot produce.
    (lib.cmakeBool "SUNSHINE_ENABLE_NV_TRUEHDR" false)
    (lib.cmakeBool "SUNSHINE_ENABLE_TRAY" false)
    (lib.cmakeFeature "FFMPEG_PREPARED_BINARIES" "${ffmpegPrebuilt}")
    (lib.cmakeFeature "SUNSHINE_ASSETS_DIR" "share/vibepollo")
    (lib.cmakeFeature "SUNSHINE_EXECUTABLE_PATH" "${placeholder "out"}/bin/vibepollo")
  ];

  env = {
    BUILD_VERSION = finalAttrs.version;
    BRANCH = "master";
    COMMIT = finalAttrs.version;
    # Upstream uses zlib directly but only links it through optional dependencies left out here.
    NIX_LDFLAGS = "-lz";
  };

  ninjaFlags = [ "sunshine" ];

  installPhase = ''
    runHook preInstall
    install -Dm755 vibepollo "$out/bin/vibepollo"
    # Virtual gamepad access for the logged-in user (uinput, uhid, and the emulated pads).
    install -Dm644 ../src_assets/linux/misc/60-sunshine.rules "$out/lib/udev/rules.d/60-vibepollo.rules"
    # Upstream renamed the emulated pads but not their rules.
    sed -i -E 's/"Sunshine (PS5|X-Box One|Nintendo) /"Apollo \1 /' "$out/lib/udev/rules.d/60-vibepollo.rules"
    assets="$out/share/vibepollo"
    mkdir -p "$assets"
    cp -r --no-preserve=mode ../src_assets/common/assets/. ../src_assets/linux/assets/. "$assets/"
    rm -rf "$assets/web" "$assets/web-legacy"
    cp -r --no-preserve=mode ${finalAttrs.passthru.legacyWebUi} "$assets/web"
    cp -r --no-preserve=mode ${finalAttrs.passthru.webUi} "$assets/web/v2"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/vibepollo" --version | grep -F '${finalAttrs.version}'
    runHook postInstallCheck
  '';

  passthru = {
    # Current web interface, served under /v2.
    webUi = buildNpmPackage {
      pname = "vibepollo-web-ui";
      version = finalAttrs.version;
      src = finalAttrs.src;
      sourceRoot = "${finalAttrs.src.name}/src_assets/common/assets/web";
      npmDepsHash = "sha256-QBFQRhp6QFJZgOU2mQNj/yGA+mZm0wF7GRDgeVP4olA=";
      npmFlags = [ "--ignore-scripts" ];
      env.SUNSHINE_WEB_OUTPUT_DIR = "dist";
      # Skip upstream's type check, which also needs the legacy interface's dependencies.
      buildPhase = ''
        runHook preBuild
        npm run tokens
        npx vite build
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        cp -r dist "$out"
        runHook postInstall
      '';
    };
    # Previous web interface, still served at the root and linked from the current one.
    legacyWebUi = buildNpmPackage {
      pname = "vibepollo-legacy-web-ui";
      version = finalAttrs.version;
      src = finalAttrs.src;
      sourceRoot = "${finalAttrs.src.name}/src_assets/common/assets/web-legacy";
      npmDepsHash = "sha256-xTh4IcoX1LKUIhUKMcZW/32Zm3alx04DFOGElP322uw=";
      npmFlags = [ "--ignore-scripts" ];
      env.SUNSHINE_LEGACY_WEB_OUTPUT_DIR = "dist";
      installPhase = ''
        runHook preInstall
        cp -r dist "$out"
        runHook postInstall
      '';
    };
    # Follows stable releases; upstream also publishes near-daily prereleases.
    updateScript = packageUpdater.script {
      attr = "vibepollo";
      file = ./default.nix;
      nixUpdateArgs = [
        "--use-github-releases"
        "--subpackage"
        "webUi"
        "--subpackage"
        "legacyWebUi"
      ];
      postUpdate = ./post-update.ts;
    };
  };

  meta = {
    description = "Self-hosted game stream host for Moonlight, forked from Apollo and Sunshine";
    homepage = "https://github.com/Nonary/Vibepollo";
    changelog = "https://github.com/Nonary/Vibepollo/releases/tag/${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    mainProgram = "vibepollo";
    platforms = [ "x86_64-linux" ];
  };
})
