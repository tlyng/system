# k3s node. ripper is the (single) server; shredder joins as an agent.
{ config, lib, ... }:
let
  cfg = config.my.k8s.k3s;
in
{
  options.my.k8s.k3s = {
    enable = lib.mkEnableOption "k3s";
    role = lib.mkOption {
      type = lib.types.enum [
        "server"
        "agent"
      ];
      default = "server";
    };
    serverAddr = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "https://10.0.1.14:6443";
      description = "API server to join (agents).";
    };
    tokenFile = lib.mkOption {
      # A string, not a path: a path literal would copy the secret into the store
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/var/lib/rancher/k3s/token";
      description = ''
        Join token file (agents), placed by hand outside the store. Copy it from the
        server's /var/lib/rancher/k3s/server/node-token. k3s waits until it exists.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.k3s = {
      enable = true;
      inherit (cfg) role;
      serverAddr = lib.mkIf (cfg.role == "agent") cfg.serverAddr;
      tokenFile = lib.mkIf (cfg.tokenFile != null) cfg.tokenFile;
      extraFlags = lib.optionals (cfg.role == "server") [
        # kubectl as torkel (wheel) without sudo
        "--write-kubeconfig-mode=0640"
        "--write-kubeconfig-group=wheel"
        # Ingress will be Envoy Gateway
        "--disable=traefik"
      ];
      # Drain pods cleanly on shutdown/reboot instead of leaving them dangling
      gracefulNodeShutdown.enable = true;
    };

    # Agents: don't start (or crash-loop) until the join token has been placed
    systemd.services.k3s.unitConfig.ConditionPathExists = lib.mkIf (
      cfg.role == "agent" && cfg.tokenFile != null
    ) cfg.tokenFile;

    environment.variables.KUBECONFIG = lib.mkIf (cfg.role == "server") "/etc/rancher/k3s/k3s.yaml";

    networking.firewall = {
      allowedTCPPorts = [ 10250 ] ++ lib.optional (cfg.role == "server") 6443;
      allowedUDPPorts = [ 8472 ]; # vxlan between nodes (flannel or Cilium)
      trustedInterfaces = lib.mkIf (!config.my.k8s.cilium.enable) [
        "cni0"
        "flannel.1"
      ];
    };
  };
}
