{
  lib,
  stdenvNoCC,
  fetchurl,
  libarchive,
  cabextract,
  packageUpdater,
  vodka-exe,
}:
let
  # Microsoft Windows SDK cabinet holding the x64 d3dcompiler_47.dll that VODKA's linux/setup.sh
  # downloads; the cabinet and DLL hashes below are the ones that script verifies.
  shaderCompilerCabinet = fetchurl {
    url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
    hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
  };
  shaderCompilerMember = "fil3585cb2ea5db13cc0838f8d06b5c9679";
  shaderCompilerSha256 = "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "vodka";
  version = "0.9.0-rc.2";
  # The portable Windows release carries vodka.exe, shader replacements, and the linux/ wrappers.
  src = fetchurl {
    url = "https://github.com/skuza-oss/vodka/releases/download/v${finalAttrs.version}/vodka-win64.zip";
    hash = "sha256-C4gmq0H1u+AwDf6RQqHOJngmB1z/vV3QkZPQhsYhcwY=";
  };
  nativeBuildInputs = [
    libarchive
    cabextract
  ];
  unpackPhase = ''
    runHook preUnpack
    mkdir source
    bsdtar -xf "$src" -C source
    runHook postUnpack
  '';
  sourceRoot = "source";
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r . "$out/"
    # Use the patched executable; it must match the archive's shaders, so refuse mixed versions.
    [ "$version" = "${vodka-exe.version}" ] || { echo "vodka-exe is ${vodka-exe.version}, expected $version"; exit 1; }
    install -m 644 ${vodka-exe}/bin/vodka.exe "$out/vodka.exe"
    # Place the verified shader compiler beside vodka.exe, as `linux/setup.sh --install-compiler` would.
    cabextract -q -L -F ${shaderCompilerMember} -d "$TMPDIR" ${shaderCompilerCabinet}
    echo "${shaderCompilerSha256}  $TMPDIR/${shaderCompilerMember}" | sha256sum -c -
    install -m 644 "$TMPDIR/${shaderCompilerMember}" "$out/d3dcompiler_47.dll"
    runHook postInstall
  '';
  passthru.updateScript = packageUpdater.script {
    attr = "vodka";
    file = ./default.nix;
    nixUpdateArgs = [ "--use-github-releases" ];
  };
  meta = {
    description = "Xbox Series compatibility layer runtime (Windows build run through Proton)";
    homepage = "https://github.com/skuza-oss/vodka";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
})
