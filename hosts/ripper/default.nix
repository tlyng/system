# ripper: Threadripper 1950X, 128 GB RAM, GTX 1080 Ti. Headless server:
# remote builds/cache and the k3s server.
{ config, ... }:
{
  imports = [
    ./hardware.nix
    ./disko.nix
  ];

  my = {
    profiles = {
      server.enable = true;
      development.enable = true;
    };

    # Builds for shredder and xps, and serves its store to them as a binary cache.
    # clientKeys: each client's /etc/nix/builder_ed25519.pub
    buildServer = {
      enable = true;
      clientKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMAFnSI0dzZ1rcazm541zmi4ddnF6hgU3GHuwmDOXfxm nix-builder@xps"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHfggCPsmZ7NdyPtS7BxUTIt0LAsi1ZfFr1KNMW5GJVT nix-builder@shredder"
      ];
    };

    # Rex sessions, reachable from the Rex apps over SSH (modules/nixos/dev/rex.nix)
    dev.rex.enable = true;

    # GUI editors make no sense without a screen
    dev.ai.ides.enable = false;

    # k3s server; shredder joins as an agent
    k8s = {
      k3s = {
        enable = true;
        # Agents join with this, not the server token (setup: modules/nixos/k8s/k3s.nix)
        agentTokenFile = "/var/lib/rancher/k3s/agent-token";
      };
      nvidia.enable = true; # GTX 1080 Ti; also deploys the device plugin
      kata.enable = true; # RuntimeClass kata-clh (Cloud Hypervisor VMs)
      cilium = {
        enable = true;
        apiHost = config.my.k8s.nodeAddresses.ripper;
        lbPool = {
          start = "10.0.1.240";
          stop = "10.0.1.250";
        };
        # Always-on box; shredder reboots and dual-boots
        announceFrom = "ripper";
      };
      # Router forwards 80/443 to address
      gateway = {
        enable = true;
        address = "10.0.1.240";
        node = "ripper";
      };
      forgejo = {
        enable = true;
        host = "git.tlyng.no";
        admin = {
          username = "torkel";
          email = "me@tlyng.no";
        };
        runner.enable = true;
      };
      zot = {
        enable = true;
        host = "oci.tlyng.no";
        anonymousPull = [ "ci/**" ]; # the runner pulls CI build images unauthenticated
        admins = [ "torkel" ]; # uploads the CI cosign public key
      };
      longhorn = {
        enable = true;
        replicaCount = 2; # one copy on each node
      };
      # Namespace, network policy and driver account for sandbox-omp (runs on shredder)
      agentSandbox.enable = true;
    };

    hardware.nvidia = {
      enable = true;
      open = false; # Pascal
      package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    };
  };

  system.stateVersion = "26.11";
}
