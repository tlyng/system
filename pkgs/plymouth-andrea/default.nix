{ lib, stdenvNoCC }:

stdenvNoCC.mkDerivation {
  pname = "plymouth-andrea-theme";
  version = "1.0";

  # Only what gets installed, so editing README.md or this file doesn't rebuild the theme
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./andrea.plymouth
      ./andrea.script
      (lib.fileset.fileFilter (file: file.hasExt "png") ./.)
    ];
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    dir=$out/share/plymouth/themes/andrea
    mkdir -p $dir
    cp andrea.script *.png $dir/
    substitute andrea.plymouth $dir/andrea.plymouth --subst-var-by THEMEDIR "$dir"
    runHook postInstall
  '';

  meta = {
    description = "Pink building-block Plymouth boot splash with a LUKS prompt, for Andrea's XPS";
    # Artwork and script were made for this repo; there is no upstream license
    license = lib.licenses.free;
    platforms = lib.platforms.linux;
  };
}
