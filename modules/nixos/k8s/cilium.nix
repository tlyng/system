# Cilium as the cluster CNI, replacing k3s' flannel and kube-proxy. Also hands out
# LoadBalancer IPs from a LAN pool and announces them via ARP (L2 announcements),
# so ingress gets its own address instead of borrowing node IPs.
# Enable on every node: the firewall rules are needed everywhere; the server also
# switches off flannel/kube-proxy/servicelb and deploys the chart.
{ config, lib, ... }:
let
  cfg = config.my.k8s.cilium;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
in
{
  options.my.k8s.cilium = {
    enable = lib.mkEnableOption "Cilium CNI";
    apiHost = lib.mkOption {
      type = lib.types.str;
      example = "10.0.1.14";
      description = "API server address. Needed because kube-proxy (the usual route to it) is gone.";
    };
    lbPool = {
      start = lib.mkOption {
        type = lib.types.str;
        example = "10.0.1.240";
        description = "First LoadBalancer IP. Keep the range outside the router's DHCP range.";
      };
      stop = lib.mkOption {
        type = lib.types.str;
        example = "10.0.1.250";
      };
    };
    announceFrom = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "ripper";
      description = "Only this node answers ARP for LoadBalancer IPs (null: any node).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.k3s.extraFlags = lib.optionals isServer [
      "--flannel-backend=none"
      "--disable-network-policy"
      "--disable-kube-proxy"
      "--disable=servicelb" # Cilium does LoadBalancer services
    ];

    services.k3s.autoDeployCharts.cilium = lib.mkIf isServer {
      name = "cilium";
      repo = "https://helm.cilium.io";
      version = "1.20.5";
      hash = "sha256-DHWS63UXns9G3T7CIUWRbwFkxEASFOoVr7WyMLHRGiE=";
      targetNamespace = "kube-system";
      # The CNI can't wait for a CNI: run the install job on the host network
      extraFieldDefinitions.spec.bootstrap = true;
      values = {
        kubeProxyReplacement = true;
        # Service IPs are translated per packet at the pod's interface, not by hooking
        # connect() in the pod's cgroup: sockets inside Kata VMs (kata-clh) never pass
        # through the host's socket hooks, so services were unreachable from them
        socketLB.hostNamespaceOnly = true;
        # Restart the agents when their config changes (otherwise a chart upgrade
        # only updates the ConfigMap and the running agents keep the old settings)
        rollOutCiliumPods = true;
        # toFQDNs policies (agent-sandbox): in transparent mode the DNS proxy forwards
        # with the pod's address and CoreDNS' replies never reach it from Kata VMs
        # (lookups time out); from the node's address they come back to the proxy
        dnsProxy.enableTransparentMode = false;
        k8sServiceHost = cfg.apiHost;
        k8sServicePort = 6443;
        ipam.mode = "kubernetes"; # use the pod CIDRs k3s assigns each node (10.42.x.0/24)
        # CNI paths stay at the chart defaults (/opt/cni/bin, /etc/cni/net.d): that's
        # where k3s' containerd looks once flannel is off. The k3s-private dirs
        # (data/cni, agent/etc/cni/net.d) are only used with flannel.
        operator.replicas = 1;
        l2announcements.enabled = true;
        # L2 announcements hold a lease per service; the default client rate limit is too low
        k8sClientRateLimit = {
          qps = 20;
          burst = 40;
        };
        hubble = {
          relay.enabled = true;
          ui.enabled = true;
        };
      };
    };

    # Applied by k3s separately from the chart, retried until the CRDs exist
    services.k3s.manifests.cilium-lb = lib.mkIf isServer {
      content = [
        {
          apiVersion = "cilium.io/v2";
          kind = "CiliumLoadBalancerIPPool";
          metadata.name = "lan";
          spec.blocks = [ { inherit (cfg.lbPool) start stop; } ];
        }
        {
          apiVersion = "cilium.io/v2alpha1";
          kind = "CiliumL2AnnouncementPolicy";
          metadata.name = "lan";
          spec = {
            loadBalancerIPs = true;
            interfaces = [
              "^en.*"
              "^eth.*"
            ];
          }
          // lib.optionalAttrs (cfg.announceFrom != null) {
            nodeSelector.matchLabels."kubernetes.io/hostname" = cfg.announceFrom;
          };
        }
      ];
    };

    # Node-to-node only (rules in k3s.nix, with 8472/udp vxlan)
    my.k8s.nodePorts.tcp = [
      4240 # cilium-health
      4244 # hubble (relay reads each node)
    ];

    networking.firewall = {
      trustedInterfaces = [
        "cilium_host"
        "cilium_net"
        "cilium_vxlan"
        "lxc+"
      ];
      # Strict reverse-path filtering drops pod and service traffic Cilium routes itself
      checkReversePath = "loose";
    };
  };
}
