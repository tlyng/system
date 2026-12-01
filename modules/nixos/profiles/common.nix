{ config, lib, ... }:
let
  cfg = config.my.profiles.common;
in
{
  options.my.profiles.common.enable = lib.mkEnableOption "the baseline every machine gets";

  config = lib.mkIf cfg.enable {
    my = {
      boot.enable = lib.mkDefault true;
      nix.enable = lib.mkDefault true;
      locale.enable = lib.mkDefault true;
      fonts.enable = lib.mkDefault true;
      networking.enable = lib.mkDefault true;
    };

    services.fwupd.enable = true;
    services.fstrim.enable = true;
    zramSwap.enable = true;
  };
}
