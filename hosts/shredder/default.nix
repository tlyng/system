{ config, ... }:
{
  imports = [
    ./hardware.nix
    ./disko.nix
    ./vm.nix
  ];

  my = {
    profiles = {
      common.enable = true;
      desktop.enable = true;
      development.enable = true;
      media.enable = true;
    };

    hardware.nvidia = {
      enable = true;
      earlyLoad = true; # Plymouth on the G9
    };

    # Disk unlock with a touch (enrolment: modules/nixos/hardware/yubikey.nix)
    hardware.yubikey = {
      enable = true;
      luksUnlock = [ "cryptroot" ];
    };

    # ollama (CUDA) + Open WebUI on localhost:8090; models unload after 5 idle minutes
    dev.ai.local = {
      enable = true;
      models = [
        "qwen3-coder:30b"
        "gpt-oss:20b"
      ];
    };

    # Rex sessions, reachable from the Rex apps over SSH (modules/nixos/dev/rex.nix)
    dev.rex.enable = true;

    # Noctalia instead of Caelestia (the default)
    desktop.hyprland.shell = "noctalia";

    # Joins ripper's cluster with its agent token (setup: modules/nixos/k8s/k3s.nix)
    k8s = {
      nvidia.enable = true; # RTX 4090
      kata.enable = true;
      k3s = {
        enable = true;
        role = "agent";
        serverAddr = "https://${config.my.k8s.nodeAddresses.ripper}:6443";
        tokenFile = "/var/lib/rancher/k3s/token";
      };
      cilium.enable = true; # chart and settings live on ripper
      longhorn.enable = true;
      # sandbox-omp: omp in throwaway Kata VMs, credentials via a local auth gateway
      agentSandbox = {
        enable = true;
        gatewayAddress = config.my.k8s.nodeAddresses.shredder;
      };
    };
    hardware.zsa.enable = true; # Voyager
    hardware.headset = {
      enable = true;
      arctis.enable = true; # Arctis Nova Pro Wireless: ChatMix dial
    };
  };

  # Samsung Odyssey G9 OLED 49" on DP-1, read by modules/home/desktop/hyprland
  my.monitors = [
    {
      output = "DP-1";
      mode = "5120x1440@239.90";
      position = "0x0";
      scale = 1;
      bitdepth = 10;
      vrr = 1;
    }
  ];

  boot.initrd.availableKernelModules = [
    "usb_storage"
    "sd_mod"
  ];

  # Other OSes in the systemd-boot menu. Their boot files were copied by hand from
  # the old Ubuntu drive's ESP into this ESP (EFI/Microsoft, EFI/ubuntu); NixOS
  # rebuilds leave those directories alone.
  # - Windows: detected automatically from EFI/Microsoft/Boot/bootmgfw.efi
  # - Ubuntu: shim -> GRUB -> /boot on the old (dying) Kingston NV2
  boot.loader.systemd-boot.extraEntries."ubuntu.conf" = ''
    title Ubuntu (old drive)
    efi /EFI/ubuntu/shimx64.efi
    sort-key z-ubuntu
  '';

  # Builds go to ripper, and ripper's store is the first binary cache
  # (modules/nixos/core/build-server.nix)
  my.buildClient = {
    enable = true;
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIItWXQw+9zrbFQ+8tMBV1U03xv2vOjcPkWEHAhbAfIC+";
    cacheKey = "ripper-1:7AOMwLfZjzMt1U5nRx+7YwZKF/7O0yXgIXEWMT51BPo=";
  };

  system.stateVersion = "26.11";
}
