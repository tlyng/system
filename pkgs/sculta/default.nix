# Sculta: headless 3D modeling engine for AI agents (CLI + MCP server).
# Packaged from the upstream release's static musl binaries; a source build needs its
# WASM/npm parts too. Update: bump version, then refresh both hashes with
#   nix store prefetch-file <url>
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  version = "0.4.7";
  # Agent skill (the Sculta-Pipe language), installed for Claude by modules/nixos/dev/tools.nix
  skill = fetchurl {
    url = "https://raw.githubusercontent.com/wrong-nebula/sculta/v${version}/SKILL.md";
    hash = "sha256-Xvzk9/HWHRPxfFbg4xdrxcvpgm3o3LF0gzwP6iqcaic=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "sculta";
  inherit version;

  src = fetchurl {
    url = "https://github.com/wrong-nebula/sculta/releases/download/v${version}/sculta-linux-x86_64-musl.tar.gz";
    hash = "sha256-Y3LDaP8v0sVSXUAO8XRuqHZWF8DA9wGAmTMCfW0Qfyk=";
  };
  # The archive has the two binaries at its top level
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    install -Dm755 sculta sculta-mcp -t $out/bin
    install -Dm644 ${skill} $out/share/sculta/SKILL.md
    runHook postInstall
  '';

  meta = {
    description = "Headless 3D modeling engine for AI agents: Sculta-Pipe CLI and MCP server";
    homepage = "https://github.com/wrong-nebula/sculta";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "sculta";
  };
}
