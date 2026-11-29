{
  lib,
  buildNpmPackage,
  importNpmLock,
  nodejs_24,
}:
let
  manifest = builtins.fromJSON (builtins.readFile ./package.json);
in
buildNpmPackage (finalAttrs: {
  pname = "vicinae-t3-code";
  version = manifest.version;
  # Home Manager links each extension under its derivation name, so keep it stable and
  # equal to the manifest name; a versioned directory would orphan saved preferences.
  name = manifest.name;

  # Only the files the extension build reads, so local node_modules never enter the store.
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.json
      ./package-lock.json
      ./tsconfig.json
      ./assets
      ./src
    ];
  };

  nodejs = nodejs_24;

  # Fetch every npm dependency from the integrity hashes pinned in package-lock.json.
  npmDeps = importNpmLock { npmRoot = finalAttrs.src; };
  npmConfigHook = importNpmLock.npmConfigHook;

  # `vici build` type-checks, bundles each command, and copies the manifest and assets.
  npmBuildScript = "build";
  npmBuildFlags = [
    "--"
    "--out"
    "dist"
  ];

  installPhase = ''
    runHook preInstall
    cp -r dist "$out"
    runHook postInstall
  '';

  passthru.extensionName = manifest.name;

  meta = {
    description = "Vicinae extension to ask T3 Code quick questions and read the answers in the launcher";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
