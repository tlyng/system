# Longhorn distributed block storage. Node prerequisites on every node; the
# chart itself is deployed by the k3s server (helm-controller) from Nix.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.k8s.longhorn;
  isServer = config.my.k8s.k3s.enable && config.my.k8s.k3s.role == "server";
in
{
  options.my.k8s.longhorn = {
    enable = lib.mkEnableOption "Longhorn storage";
    dataPath = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/longhorn";
    };
    replicaCount = lib.mkOption {
      type = lib.types.int;
      default = 1;
      description = "Default replicas for the longhorn StorageClass (2 once two nodes have disks).";
    };
  };

  config = lib.mkIf cfg.enable {
    # iSCSI: how Longhorn attaches volumes to the node
    services.openiscsi = {
      enable = true;
      name = "iqn.2026-12.no.tlyng:${config.networking.hostName}";
    };
    boot.kernelModules = [
      "iscsi_tcp"
      "dm_crypt"
    ];
    boot.supportedFilesystems = [ "nfs" ]; # RWX volumes
    environment.systemPackages = with pkgs; [
      nfs-utils
      openiscsi
      cryptsetup
    ];

    # Longhorn runs host tools (iscsiadm, mount, ...) via nsenter with an FHS PATH
    systemd.tmpfiles.rules = [ "L+ /usr/local/bin - - - - /run/current-system/sw/bin/" ];

    # The data disk is nofail: without it, Longhorn would put replicas on the root
    # disk. k3s (and so Longhorn) waits for the mount and stays down if it fails.
    systemd.services.k3s.unitConfig.RequiresMountsFor = lib.mkIf config.services.k3s.enable [
      cfg.dataPath
    ];

    # Single replica, kept on the consuming node: for caches/scratch (e.g. the CI
    # runner's Docker disk) where copying to the other node is wasted I/O
    services.k3s.manifests.longhorn-single = lib.mkIf isServer {
      content = {
        apiVersion = "storage.k8s.io/v1";
        kind = "StorageClass";
        metadata.name = "longhorn-single";
        provisioner = "driver.longhorn.io";
        allowVolumeExpansion = true;
        reclaimPolicy = "Delete";
        volumeBindingMode = "Immediate";
        parameters = {
          numberOfReplicas = "1";
          dataLocality = "strict-local";
          staleReplicaTimeout = "30";
          fsType = "ext4";
        };
      };
    };

    services.k3s.autoDeployCharts.longhorn = lib.mkIf isServer {
      name = "longhorn";
      repo = "https://charts.longhorn.io";
      version = "1.13.0";
      hash = "sha256-5X8BDSqLzw2luLA//s9Jxbw13cJmNYjOjyK3VnthM+0=";
      targetNamespace = "longhorn-system";
      createNamespace = true;
      values = {
        # Required when a controller (not helm CLI) installs/upgrades the chart
        preUpgradeChecker.jobEnabled = false;
        persistence = {
          defaultClass = false; # k3s local-path stays the default StorageClass
          defaultClassReplicaCount = cfg.replicaCount;
        };
        defaultSettings = {
          defaultDataPath = cfg.dataPath;
          defaultReplicaCount = cfg.replicaCount;
          nodeDrainPolicy = "allow-if-replica-is-stopped";
        };
      };
    };
  };
}
