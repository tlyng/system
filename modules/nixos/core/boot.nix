{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.boot;
in
{
  options.my.boot.enable = lib.mkEnableOption "systemd-boot on EFI";

  config = lib.mkIf cfg.enable {
    boot.loader.systemd-boot = {
      enable = true;
      configurationLimit = lib.mkDefault 10;
      editor = false;
    };
    boot.loader.efi.canTouchEfiVariables = true;
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

    # Pretty, quiet boot
    boot.plymouth.enable = true;
    boot.consoleLogLevel = 3;
    # The Plymouth module adds "splash" itself; without it (servers) keep the console verbose
    boot.kernelParams = lib.mkIf config.boot.plymouth.enable [ "quiet" ];
  };
}
