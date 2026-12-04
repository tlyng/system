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
    boot.kernelParams = [
      "quiet"
      "splash"
    ];
  };
}
