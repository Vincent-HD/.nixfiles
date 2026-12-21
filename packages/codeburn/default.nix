{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchurl,
  makeWrapper,
  nodejs_24,
  packageUpdater,
}:

buildNpmPackage (finalAttrs: {
  pname = "codeburn";
  version = "0.9.29";
  nodejs = nodejs_24;
  nativeBuildInputs = [ makeWrapper ];

  # The repository tag supplies the lockfile used to materialize Codeburn's
  # production dependencies; the npm artifact supplies the published CLI and
  # dashboard bundle without rebuilding against mutable pricing endpoints.
  src = fetchFromGitHub {
    owner = "getagentseal";
    repo = "codeburn";
    rev = "v${finalAttrs.version}";
    hash = "sha256-ErRuibxE+n7yxTdcJ/6KiGOhV83s1CcH9P33nJI5/Uw=";
  };

  passthru = {
    sources.npm-artifact = fetchurl {
      url = "https://registry.npmjs.org/codeburn/-/codeburn-${finalAttrs.version}.tgz";
      hash = "sha256-esUmgRDNjfXhBT5QglVPHFb6OpjFsFXbbC42MRN7el0=";
    };
    # The npm `latest` tag names the release; nix-update also refreshes npmDepsHash.
    updateScript = packageUpdater.script {
      attr = "codeburn";
      file = ./default.nix;
      latestVersion = "curl -fsS https://registry.npmjs.org/codeburn/latest | jq -r .version";
    };
  };

  npmDepsHash = "sha256-6wpzlGENp8TDGUB0xVBSgJ6+pemN/4S1wokC1yg035Y=";
  npmInstallFlags = [ "--omit=dev" ];
  dontNpmBuild = true;

  installPhase = ''
    runHook preInstall

    packageDirectory="$out/lib/node_modules/codeburn"
    mkdir -p "$packageDirectory"
    tar -xzf "${finalAttrs.passthru.sources.npm-artifact}" --strip-components=1 -C "$packageDirectory"
    cp -r node_modules "$packageDirectory/node_modules"

    makeWrapper ${lib.getExe nodejs_24} "$out/bin/codeburn" \
      --add-flags "$packageDirectory/dist/cli.js"

    runHook postInstall
  '';

  meta = {
    description = "Local-first CLI and MCP server for analyzing AI coding-agent spend";
    homepage = "https://github.com/getagentseal/codeburn";
    changelog = "https://github.com/getagentseal/codeburn/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "codeburn";
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
    ];
  };
})
