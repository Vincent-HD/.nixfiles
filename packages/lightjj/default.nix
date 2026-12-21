{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  jujutsu,
  git,
  gh,
  xdg-utils,
  openssh,
  packageUpdater,
}:

let
  # Release artifact name and hash for each supported platform.
  artifacts = {
    "aarch64-darwin" = {
      name = "lightjj-macos-arm64";
      hash = "sha256-qng2uCZ9bi67ls6xv5o3KQfGuFeyUDlGqkC5c+qjsRA=";
    };
    "x86_64-linux" = {
      name = "lightjj-linux-x86_64";
      hash = "sha256-p/6TZUGEoUGB78s/SBptllN5G8Inpdx1ArrHQxk3cpc=";
    };
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "lightjj";
  version = "1.46.0";

  src = finalAttrs.passthru.sources.${stdenvNoCC.hostPlatform.system};

  nativeBuildInputs = [ makeWrapper ];

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    install -Dm755 "$src" "$out/bin/lightjj"
    wrapProgram "$out/bin/lightjj" \
      --prefix PATH : ${
        lib.makeBinPath [
          jujutsu
          git
          gh
          xdg-utils
          openssh
        ]
      }
  '';

  passthru = {
    # Every platform's fetch, so one host can refresh all hashes.
    sources = lib.mapAttrs (
      _system: artifact:
      fetchurl {
        url = "https://github.com/chronologos/lightjj/releases/download/v${finalAttrs.version}/${artifact.name}";
        hash = artifact.hash;
      }
    ) artifacts;
    updateScript = packageUpdater.script {
      attr = "lightjj";
      file = ./default.nix;
      nixUpdateArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "Fast browser UI for Jujutsu version control";
    homepage = "https://github.com/chronologos/lightjj";
    license = lib.licenses.mit;
    mainProgram = "lightjj";
    platforms = builtins.attrNames artifacts;
  };
})
