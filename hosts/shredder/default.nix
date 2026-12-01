{ ... }:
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

    hardware.nvidia.enable = true;

    # Joins ripper's cluster. Token: copy ripper's server/node-token to tokenFile
    k8s = {
      k3s = {
        enable = true;
        role = "agent";
        serverAddr = "https://10.0.1.14:6443";
        tokenFile = "/var/lib/rancher/k3s/token";
      };
      longhorn.enable = true;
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

  boot.initrd.availableKernelModules = [ "usb_storage" "sd_mod" ];

  system.stateVersion = "26.11";
}
