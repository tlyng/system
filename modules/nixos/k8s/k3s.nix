# k3s node. ripper is the (single) server; shredder joins as an agent.
#
# Agents join with an agent-only token (agentTokenFile on the server): unlike the
# server token (node-token) it can't join servers or decrypt the bootstrap data.
# One-time setup (docs.k3s.io/cli/token), as root:
#   1. On the server, the token's password (k3s creates one like this at start if
#      the file is missing, so it never crash-loops on it):
#        (umask 077; head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' \
#          > /var/lib/rancher/k3s/agent-token)
#   2. Switch the server; k3s restarts with --agent-token-file. Agents that joined
#      with the server token keep working: it still admits agents.
#   3. On the server, print the agent token in secure format (cluster CA hash from
#      the server token, user "node"):
#        echo "$(sed 's/::.*//' /var/lib/rancher/k3s/server/token)::node:$(cat /var/lib/rancher/k3s/agent-token)"
#   4. On each agent, write that line to tokenFile (/var/lib/rancher/k3s/token) with
#      mode 0600, then `systemctl restart k3s`.
# A new agent token takes the same steps 2-4; agents with the old one fail to rejoin.
# Adding or changing the agent token rewrites server/cred/passwd, and at the next
# server restart k3s refuses to start ("cred/passwd newer than datastore") even
# when the content matches. Move that file aside and restart; k3s restores it from
# the datastore. Happened once on 2026-12-04; after the restore it stays in sync.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.k3s;
  node = config.networking.hostName;
  # The other nodes: node-to-node ports are open to these only
  peers = lib.attrValues (removeAttrs config.my.k8s.nodeAddresses [ node ]);
  allowFromPeers =
    proto: ports:
    lib.optionalString (ports != [ ]) (
      lib.concatMapStrings (addr: ''
        iptables -A nixos-fw -p ${proto} -m multiport --dports ${
          lib.concatMapStringsSep "," toString ports
        } -s ${addr} -j nixos-fw-accept
      '') peers
    );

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
  options.my.k8s.nodeAddresses = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    # The cluster's nodes, set here once for every host
    default = {
      ripper = "10.0.1.14";
      shredder = "10.0.1.7";
    };
    description = "LAN IPv4 address of each cluster node, by hostname.";
  };
  options.my.k8s.nodePorts = {
    tcp = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      internal = true;
      description = "TCP ports open only to the other nodes in nodeAddresses.";
    };
    udp = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      internal = true;
      description = "UDP ports open only to the other nodes in nodeAddresses.";
    };
  };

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
        Join token file (agents), placed by hand outside the store; see the setup at
        the top of k3s.nix. k3s is skipped while it's missing and starts once it
        appears.
      '';
    };
    agentTokenFile = lib.mkOption {
      # A string, not a path: a path literal would copy the secret into the store
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/var/lib/rancher/k3s/agent-token";
      description = ''
        Agent-only join token (server), outside the store. Not k3s' own
        server/agent-token, which k3s writes itself. Created at start if missing.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.k3s = {
      enable = true;
      inherit (cfg) role;
      serverAddr = lib.mkIf (cfg.role == "agent") cfg.serverAddr;
      tokenFile = lib.mkIf (cfg.tokenFile != null) cfg.tokenFile;
      agentTokenFile = lib.mkIf (cfg.agentTokenFile != null) cfg.agentTokenFile;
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

    # Agents: don't start (or crash-loop) until the join token has been placed.
    # The condition only skips the start; the path unit below starts k3s once the
    # file is written.
    systemd.services.k3s.unitConfig.ConditionPathExists = lib.mkIf (
      cfg.role == "agent" && cfg.tokenFile != null
    ) cfg.tokenFile;
    systemd.paths.k3s-token = lib.mkIf (cfg.role == "agent" && cfg.tokenFile != null) {
      wantedBy = [ "multi-user.target" ];
      # PathChanged, not PathExists: the latter would restart k3s after every stop
      pathConfig = {
        PathChanged = cfg.tokenFile;
        Unit = "k3s.service";
      };
    };

    # k3s exits on a missing --agent-token-file; Restart=always would crash-loop it
    systemd.services.k3s.preStart = lib.mkIf (cfg.agentTokenFile != null) ''
      if [ ! -s ${lib.escapeShellArg cfg.agentTokenFile} ]; then
        (umask 077; head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > ${lib.escapeShellArg cfg.agentTokenFile})
      fi
    '';

    environment.variables.KUBECONFIG = lib.mkIf (cfg.role == "server") "/etc/rancher/k3s/k3s.yaml";

    my.k8s.nodePorts = {
      tcp = [ 10250 ]; # kubelet (API server, metrics)
      udp = [ 8472 ]; # vxlan between nodes (flannel or Cilium)
    };

    networking.firewall = {
      # 6443 stays open to the LAN: kubectl from the desktops
      allowedTCPPorts = lib.optional (cfg.role == "server") 6443;
      # iptables backend (nftables is off). nixos-fw is flushed on every firewall
      # (re)start, so these need no stop commands.
      extraCommands =
        allowFromPeers "tcp" config.my.k8s.nodePorts.tcp + allowFromPeers "udp" config.my.k8s.nodePorts.udp;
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
