# xps: Dell XPS 15 9500 laptop. i9-10885H, 32 GB RAM, 1 TB NVMe, 3840x2400 panel,
# Intel UHD + GTX 1650 Ti Mobile (PRIME offload), Wi-Fi only (QCA6390).
# Desktop + development like shredder; not in the k3s cluster (Wi-Fi, sleeps).
{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disko.nix
    # thermald profile, fingerprint reader (Goodix), laptop power defaults
    inputs.nixos-hardware.nixosModules.dell-xps-15-9500
  ];

  my = {
    profiles = {
      common.enable = true;
      desktop.enable = true;
      development.enable = true;
      media.enable = true;
      games.enable = true; # Flatpak + Sober (Roblox), on the NVIDIA GPU
      education.enable = true; # Chrome, "Skole" (Google Classroom), LibreOffice
    };

    hardware.nvidia = {
      enable = true; # Turing: open kernel module (the default)
      prime = {
        offload = true; # `nvidia-offload <cmd>` (games get it automatically)
        # Hyprland can't render on the GTX 1650 Ti here: it has no display outputs
        # (eDP and USB-C/DP all hang off the iGPU), so aquamarine skips it. The
        # desktop runs on Intel with light effects instead (see below).
        primary = "intel";
        intelBusId = "PCI:0:2:0"; # lspci 00:02.0
        nvidiaBusId = "PCI:1:0:0"; # lspci 01:00.0
      };
    };
  };

  # Norwegian first (US as alternative, Alt+Shift switches); Caps Lock stays Caps Lock
  my.locale = {
    kbLayout = "no,us";
    kbOptions = "grp:alt_shift_toggle";
  };
  # The console (and the LUKS prompt at boot) keeps the US layout the disk
  # passphrase was typed with at install time
  console.useXkbConfig = lib.mkForce false;
  console.keyMap = "us";

  # UHD 630 driving a 4K panel: no blur/shadows/inactive dimming in Hyprland
  my.desktop.hyprland.lightEffects = true;

  # Built-in 15.6" 3840x2400 panel; external monitors fall back to preferred/auto
  my.monitors = [
    {
      output = "eDP-1";
      mode = "3840x2400@60";
      position = "0x0";
      scale = 2;
    }
  ];

  # Andrea's laptop. Torkel has no account here: he administers it as root with his
  # SSH key (deploy from shredder: nh os switch . -H xps --target-host root@xps).
  # Andrea isn't in wheel: root stays Torkel's.
  my.user = {
    name = "andrea";
    fullName = "Andrea Lyng";
    email = "";
    sshKeys = [ ];
    admin = false;
    rootSsh = true;
  };

  # Andrea's own boot splash (pkgs/plymouth-andrea): pink block heart, and the
  # LUKS prompt inside it. Plymouth is on for all hosts (core/boot.nix) and the
  # initrd already loads i915 for the panel; Stylix's splash steps aside.
  boot.plymouth = {
    theme = "andrea";
    themePackages = [ (pkgs.callPackage ../../pkgs/plymouth-andrea { }) ];
  };
  stylix.targets.plymouth.enable = false;
  # Straight to the splash: the systemd-boot menu shows only while Space is held
  boot.loader.timeout = 0;

  # Dell firmware workaround nixos-hardware's XPS 15 9500 module sets with
  # mkDefault, which our plain kernelParams definitions (modules) discard
  boot.kernelParams = [ "acpi_rev_override" ];

  # Builds go to ripper, and ripper's store is the first binary cache
  # (modules/nixos/core/build-server.nix)
  my.buildClient = {
    enable = true;
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIItWXQw+9zrbFQ+8tMBV1U03xv2vOjcPkWEHAhbAfIC+";
    cacheKey = "ripper-1:7AOMwLfZjzMt1U5nRx+7YwZKF/7O0yXgIXEWMT51BPo=";
  };

  system.stateVersion = "26.11";
}
