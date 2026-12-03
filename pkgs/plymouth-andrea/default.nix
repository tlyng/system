{ stdenvNoCC }:

stdenvNoCC.mkDerivation {
  pname = "plymouth-andrea-theme";
  version = "1.0";

  src = ./.;

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    dir=$out/share/plymouth/themes/andrea
    mkdir -p $dir
    cp andrea.script *.png $dir/
    substitute andrea.plymouth $dir/andrea.plymouth --subst-var-by THEMEDIR "$dir"
    runHook postInstall
  '';
}
