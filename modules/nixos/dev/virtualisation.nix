{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.dev.virtualisation;
in
{
  options.my.dev.virtualisation.enable = lib.mkEnableOption "podman + libvirt/KVM";

  config = lib.mkIf cfg.enable {
    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
    };

    virtualisation.libvirtd = {
      enable = true;
      onBoot = "ignore";
      onShutdown = "shutdown";
      qemu.swtpm.enable = true;
    };
    programs.virt-manager.enable = true;

    environment.systemPackages = with pkgs; [
      podman-compose
      podman-tui
      dive
    ];

    my.user.extraGroups = [
      "libvirtd"
      "kvm"
    ];
  };
}
