{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.dev.tools;
in
{
  options.my.dev.tools = {
    enable = lib.mkEnableOption "development tooling";
    kubernetes = lib.mkEnableOption "kubernetes tooling" // {
      default = true;
    };
    # GUI and app SDKs: only where there's a screen (on with the desktop profile)
    appDev = lib.mkEnableOption "Godot and Flutter" // {
      default = config.my.profiles.desktop.enable;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      [
        gnumake
        gcc
        just
        gh
        jq
        yq-go
        httpie
        curl
        wget
        unzip
        dig
      ]
      ++ lib.optionals cfg.kubernetes [
        kubectl
        kubecolor
        kubectx
        kubernetes-helm
        kustomize
        kind
        skaffold
        fluxcd
        kyverno
        k9s
      ]
      ++ lib.optionals cfg.appDev [
        godot # game engine/editor (GDScript); godot-mono for C#
        godot-export-templates-bin # export games without downloading templates in the editor
        flutter # Flutter + Dart; Linux desktop and web targets (Android needs an SDK)
      ];
  };
}
