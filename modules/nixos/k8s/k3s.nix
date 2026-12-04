# k3s node. ripper is the (single) server; shredder joins as an agent.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.k3s;
  node = config.networking.hostName;

  # logind announces a shutdown to the kubelet and to this script at once. The
  # kubelet's graceful shutdown marks the node not-ready, and pods that tolerate
  # that (cilium-operator) kept being scheduled back onto it and rejected: ~100
  # dead pods per reboot. Cordoned, the node takes no new pods. The annotation
  # marks a cordon of ours, undone at the next boot; a cordon by hand stays.
  cordonOnShutdown = pkgs.writeShellApplication {
    name = "k3s-cordon-on-shutdown";
    runtimeInputs = [
      config.services.k3s.package
      pkgs.systemd
      pkgs.coreutils
    ];
    text = ''
      node=${node}
      mark=my.k8s/cordoned-for-shutdown
      # The node's own kubelet credentials: allowed to change this Node object only
      kc() { timeout 20 k3s kubectl --kubeconfig /var/lib/rancher/k3s/agent/kubelet.kubeconfig "$@"; }
      wait_shutdown() { # $1: true (starting) or false (cancelled)
        until [[ $(busctl --system --json=short wait org.freedesktop.login1 \
          /org/freedesktop/login1 org.freedesktop.login1.Manager PrepareForShutdown) == *"[$1]"* ]]; do :; done
      }

      if [[ ''${1:-} == cordon ]]; then # runs under the delay inhibitor below
        wait_shutdown true
        if [[ $(kc get node "$node" -o 'jsonpath={.spec.unschedulable}') != true ]]; then
          kc annotate --overwrite node "$node" "$mark=true"
          kc cordon "$node"
        fi
        exit 0
      fi

      uncordon_if_ours() {
        until kc get node "$node" >/dev/null 2>&1; do sleep 5; done
        if [[ $(kc get node "$node" -o 'jsonpath={.metadata.annotations.my\.k8s/cordoned-for-shutdown}') == true ]]; then
          kc uncordon "$node"
          kc annotate node "$node" "$mark-"
        fi
      }

      uncordon_if_ours
      while true; do
        systemd-inhibit --what=shutdown --mode=delay --who=k3s-cordon-on-shutdown \
          --why="cordon $node before the kubelet's graceful shutdown" "$0" cordon
        wait_shutdown false # cancelled after all
        uncordon_if_ours
      done
    '';
  };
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

    systemd.services.k3s-cordon-on-shutdown = {
      description = "Cordon this k3s node as soon as a shutdown starts";
      # multi-user.target, not k3s.service: a switch only starts new units that an
      # active target wants
      wantedBy = [ "multi-user.target" ];
      after = [ "k3s.service" ];
      serviceConfig = {
        ExecStart = lib.getExe cordonOnShutdown;
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
