{ config, lib, pkgs, ... }:
let
  cfg = config.my.dev.tools;
in
{
  options.my.dev.tools = {
    enable = lib.mkEnableOption "development tooling";
    kubernetes = lib.mkEnableOption "kubernetes tooling" // { default = true; };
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
      ];
  };
}
