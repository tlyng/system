{ config, lib, ... }:
let
  cfg = config.my.profiles.desktop;
in
{
  options.my.profiles.desktop.enable = lib.mkEnableOption "a Hyprland desktop";

  config = lib.mkIf cfg.enable {
    my = {
      hardware.audio.enable = lib.mkDefault true;
      hardware.bluetooth.enable = lib.mkDefault true;
      desktop = {
        hyprland.enable = lib.mkDefault true;
        sddm.enable = lib.mkDefault true;
        theme.enable = lib.mkDefault true;
        apps.enable = lib.mkDefault true;
      };
    };
  };
}
