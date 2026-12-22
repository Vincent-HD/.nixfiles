{
  fetchFromGitHub,
  gamescope,
  packageUpdater,
  enableExecutable ? true,
  enableWsi ? false,
}:
# Valve's gamescope through the nixpkgs recipe, pinned to a newer release than nixpkgs ships.
# 3.17.2 and later stop signalling a buffer's release point on Xwayland's buffer-less pointer-warp
# commits; without that fix the VODKA picture freezes as soon as the mouse moves.
# Drop this package and use pkgs.gamescope once the locked nixpkgs has 3.17.2 or later.
(gamescope.override {
  enableExecutable = enableExecutable;
  enableWsi = enableWsi;
}).overrideAttrs
  (
    finalAttrs: previousAttrs: {
      version = "3.17.3";

      src = fetchFromGitHub {
        owner = "ValveSoftware";
        repo = "gamescope";
        tag = finalAttrs.version;
        fetchSubmodules = true;
        hash = "sha256-EG1ybkS7I9aCqmbGIZhnmY6V6MlMzY9AJwXhatNYmZ0=";
      };

      passthru = previousAttrs.passthru // {
        # The tag filter skips non-release tags such as dmemcg-experimental.
        updateScript = packageUpdater.script {
          attr = "gamescope";
          file = ./default.nix;
          nixUpdateArgs = [ "--version-regex=^([0-9]+\\.[0-9]+\\.[0-9]+)$" ];
        };
      };
    }
  )
