{
  lib,
  makeRustPlatform,
  rust-bin,
  llvmPackages,
  windows-sdk,
  fetchFromGitHub,
  packageUpdater,
}:
let
  target = "x86_64-pc-windows-msvc";
  # nixpkgs' own MSVC cross toolchain does not build; use upstream's pinned Rust release, whose
  # official distribution includes the Windows standard library.
  toolchain = rust-bin.stable."1.98.1".minimal.override { targets = [ target ]; };
  rustPlatform = makeRustPlatform {
    cargo = toolchain;
    rustc = toolchain;
  };
  sdkInclude = "${windows-sdk}/sdk/include";
  sdkLib = "${windows-sdk}/sdk/lib";
in
# vodka.exe cross-built from the runtime's release tag, only to carry the patch below; the other
# runtime files still come from the release archive in packages/vodka.
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "vodka-exe";
  version = "0.9.0-rc.2";
  src = fetchFromGitHub {
    owner = "skuza-oss";
    repo = "vodka";
    tag = "v${finalAttrs.version}";
    hash = "sha256-xmweGCv82fOgn3NcJMI/avGwXoCnFk618bwWjMbX+Og=";
  };
  cargoHash = "sha256-56eYNQlwNfKHaCVjDpEg0cTcR8Hx2Q8MmGAyAgJKOjo=";

  # skuza-oss/vodka#1837: LARP_ALIAS_TILED=force allows tiled alias heaps on NVIDIA under Wine.
  postPatch = ''
    substituteInPlace crates/larp-gpu/src/vendor.rs \
      --replace-fail 'Some("1") => !wine,' 'Some("1") => !wine,
            Some(v) if v.eq_ignore_ascii_case("force") => !amd,'
    # The release archive already ships the compiled replacement shaders.
    substituteInPlace apps/larp/build.rs --replace-fail "    replacements();" ""
  '';

  nativeBuildInputs = [
    llvmPackages.clang-unwrapped
    llvmPackages.lld
    llvmPackages.llvm
  ];

  # Same CPU baseline and identity as scripts/build-release.ps1.
  env = {
    RUSTFLAGS = "-C target-cpu=x86-64-v3";
    CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = "lld-link";
    CC_x86_64_pc_windows_msvc = "clang-cl";
    CXX_x86_64_pc_windows_msvc = "clang-cl";
    AR_x86_64_pc_windows_msvc = "llvm-lib";
    CFLAGS_x86_64_pc_windows_msvc = "--target=${target} -Wno-unused-command-line-argument";
    CXXFLAGS_x86_64_pc_windows_msvc = "--target=${target} -Wno-unused-command-line-argument";
    INCLUDE = lib.concatStringsSep ";" [
      "${llvmPackages.clang-unwrapped.lib}/lib/clang/${lib.versions.major llvmPackages.clang-unwrapped.version}/include"
      "${windows-sdk}/crt/include"
      "${sdkInclude}/ucrt"
      "${sdkInclude}/um"
      "${sdkInclude}/shared"
    ];
    LIB = lib.concatStringsSep ";" [
      "${windows-sdk}/crt/lib/x64"
      "${sdkLib}/ucrt/x64"
      "${sdkLib}/um/x64"
    ];
    VODKA_BUILD_ID = finalAttrs.version;
  };
  buildPhase = ''
    runHook preBuild
    cargo build --offline --locked --release --target ${target} -p larp -j "$NIX_BUILD_CORES"
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm644 "target/${target}/release/vodka.exe" "$out/bin/vodka.exe"
    runHook postInstall
  '';
  dontFixup = true;
  # The tests need Windows and a D3D12 device.
  doCheck = false;

  passthru.updateScript = packageUpdater.script {
    attr = "vodka-exe";
    file = ./default.nix;
    nixUpdateArgs = [ "--use-github-releases" ];
  };

  meta = {
    description = "VODKA runtime executable with tiled alias heaps available under Wine";
    homepage = "https://github.com/skuza-oss/vodka";
    license = lib.licenses.gpl3Plus;
  };
})
