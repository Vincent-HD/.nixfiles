{
  lib,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  makeWrapper,
  git,
  xdg-utils,
  packageUpdater,
}:

let
  # Release binary name and hash for each supported platform.
  artifacts = {
    "x86_64-linux" = {
      name = "plannotator-linux-x64";
      hash = "sha256-FRYIQa6/YABsOiTK5E48bBVbGMGd+Ynbpx3BVRte/Fg=";
    };
    "aarch64-linux" = {
      name = "plannotator-linux-arm64";
      hash = "sha256-Sb3xlaWnVtIWVzRvDlY848hOPKAmU1QnQOi72bL3BYs=";
    };
    "x86_64-darwin" = {
      name = "plannotator-darwin-x64";
      hash = "sha256-lWoaNK+wVfZ08qc3246LXk8cRU816Ob2PhtkNskibSs=";
    };
    "aarch64-darwin" = {
      name = "plannotator-darwin-arm64";
      hash = "sha256-jiS/TpYi4ZwmxtUTVb3g/KQRQvwUfEX3HOnsHr6TqII=";
    };
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "plannotator";
  version = "0.29.50";

  src = finalAttrs.passthru.sources.${stdenvNoCC.hostPlatform.system};

  nativeBuildInputs = [ makeWrapper ];

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 "$src" "$out/bin/plannotator"
    mkdir -p "$out/share/plannotator"
    cp -r "${finalAttrs.passthru.sources.core-skills}/apps/skills/core" "$out/share/plannotator/skills"

    wrapProgram "$out/bin/plannotator" \
      --prefix PATH : ${
        lib.makeBinPath ([ git ] ++ lib.optionals stdenvNoCC.hostPlatform.isLinux [ xdg-utils ])
      }

    runHook postInstall
  '';

  passthru = {
    # Every platform's fetch, plus the upstream shared Agent Skills at the same tag.
    sources =
      lib.mapAttrs (
        _system: artifact:
        fetchurl {
          url = "https://github.com/backnotprop/plannotator/releases/download/v${finalAttrs.version}/${artifact.name}";
          hash = artifact.hash;
        }
      ) artifacts
      // {
        core-skills = fetchFromGitHub {
          owner = "backnotprop";
          repo = "plannotator";
          rev = "v${finalAttrs.version}";
          hash = "sha256-DwXKiVK6QbXYFGdcmO7Z3NDyz/MCfvuzWPvrajpwjDQ=";
        };
      };
    updateScript = packageUpdater.script {
      attr = "plannotator";
      file = ./default.nix;
      nixUpdateArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "Browser-based plan, code, and document review for coding agents";
    homepage = "https://plannotator.ai";
    changelog = "https://github.com/backnotprop/plannotator/releases/tag/v${finalAttrs.version}";
    license = [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    mainProgram = "plannotator";
    platforms = builtins.attrNames artifacts;
  };
})
