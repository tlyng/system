# ripper: Threadripper 1950X, 128 GB RAM, GTX 1080 Ti. Headless server:
# remote builds/cache and k3s server later (see the plan in the README).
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

    # GUI editors make no sense without a screen
    dev.ai.ides.enable = false;

    # k3s server; shredder joins as an agent
    k8s = {
      k3s.enable = true;
      cilium = {
        enable = true;
        apiHost = "10.0.1.14";
        lbPool = { start = "10.0.1.240"; stop = "10.0.1.250"; };
      };
      longhorn = {
        enable = true;
        replicaCount = 2; # one copy on each node
      };
    };

    hardware.nvidia = {
      enable = true;
      open = false; # Pascal
      package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    };
  };

  system.stateVersion = "26.11";
}
