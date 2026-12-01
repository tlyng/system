# k3s node. ripper is the (single) server; shredder will join later as an agent.
{ config, lib, ... }:
let
  cfg = config.my.k8s.k3s;
in
{
  options.my.k8s.k3s = {
    enable = lib.mkEnableOption "k3s";
    role = lib.mkOption {
      type = lib.types.enum [ "server" "agent" ];
      default = "server";
    };
    serverAddr = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "https://10.0.1.14:6443";
      description = "API server to join (agents).";
    };
    tokenFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Join token (agents). The server generates one at /var/lib/rancher/k3s/server/node-token.";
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
      ];
      # Drain pods cleanly on shutdown/reboot instead of leaving them dangling
      gracefulNodeShutdown.enable = true;
    };

    environment.variables.KUBECONFIG = lib.mkIf (cfg.role == "server") "/etc/rancher/k3s/k3s.yaml";

    networking.firewall = {
      allowedTCPPorts = [ 10250 ] ++ lib.optional (cfg.role == "server") 6443;
      allowedUDPPorts = [ 8472 ]; # flannel vxlan
      trustedInterfaces = [ "cni0" "flannel.1" ];
    };
  };
}
