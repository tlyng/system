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

    hardware.nvidia = {
      enable = true;
      open = false; # Pascal
      package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    };
  };

  system.stateVersion = "26.11";
}
