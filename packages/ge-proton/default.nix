{
  lib,
  stdenvNoCC,
  fetchzip,
  packageUpdater,
}:
# Recent GE-Proton build for umu-launched tools; nixpkgs' proton-ge-bin can lag behind upstream.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ge-proton";
  version = "11-19";
  src = fetchzip {
    url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/GE-Proton${finalAttrs.version}/GE-Proton${finalAttrs.version}-x86_64.tar.gz";
    hash = "sha256-Q4C1QvTd1Smnn4cisDpKZkmldcCVGdcdCBLLwsbTXr0=";
  };
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;
  # The output is the Proton directory itself, usable directly as PROTONPATH.
  installPhase = ''
    runHook preInstall
    cp -r . "$out"
    runHook postInstall
  '';
  # Follow published releases only: upstream sometimes pushes tags whose CI never produces a release.
  passthru.updateScript = packageUpdater.script {
    attr = "ge-proton";
    file = ./default.nix;
    latestVersion = "github-api repos/GloriousEggroll/proton-ge-custom/releases | jq -er 'map(select(.prerelease == false)) | .[0].tag_name | ltrimstr(\"GE-Proton\")'";
  };
  meta = {
    description = "Proton build with additional game fixes, packaged as a standalone PROTONPATH";
    homepage = "https://github.com/GloriousEggroll/proton-ge-custom";
    license = lib.licenses.bsd3;
    platforms = [ "x86_64-linux" ];
  };
})
