{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  installShellFiles,
  makeWrapper,
  nodejs-slim,
}:

let
  # Official npm binary package and hash for each host platform.
  artifacts = {
    "x86_64-linux" = {
      name = "exe.linux-x64";
      hash = "sha256-Zy9oQsxn8hQbHUUvRW2NyyYtCR5Gca+qPGEmZ4BuVM4=";
    };
    "aarch64-darwin" = {
      name = "exe.darwin-arm64";
      hash = "sha256-5M85mVHWFm6YQ79QwHqROcW1968CPfzxgbaJgJwPjDo=";
    };
  };
  artifact = artifacts.${stdenv.hostPlatform.system};
in
# pnpm 12 is a Rust program that takes about 20 minutes to compile; use its official binary.
stdenv.mkDerivation (finalAttrs: {
  pname = "pnpm";
  version = "12.26.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/@pnpm/${artifact.name}/-/${artifact.name}-${finalAttrs.version}.tgz";
    hash = artifact.hash;
  };

  nativeBuildInputs = [
    installShellFiles
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

  dontBuild = true;
  # Stripping would invalidate the signature of the Darwin binary.
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 pnpm "$out/bin/pnpm"
    makeWrapper "$out/bin/pnpm" "$out/bin/pnpx" --add-flag dlx
    ln -s pnpm "$out/bin/pn"
    ln -s pnpx "$out/bin/pnx"
    runHook postInstall
  '';

  # fetchPnpmDeps reads these two attributes from the pnpm package it is given.
  passthru = {
    majorVersion = lib.versions.major finalAttrs.version;
    nodejs-slim = nodejs-slim;
  };

  meta = {
    description = "Fast, disk space efficient package manager for JavaScript (official binary)";
    homepage = "https://pnpm.io/";
    changelog = "https://github.com/pnpm/pnpm/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "pnpm";
    platforms = builtins.attrNames artifacts;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
