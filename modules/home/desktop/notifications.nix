{ config, lib, ... }:
let
  cfg = config.my.notifications;
in
{
  options.my.notifications.enable = lib.mkEnableOption "mako notifications + swayosd";

  config = lib.mkIf cfg.enable {
    services.mako = {
      enable = true;
      settings = {
        anchor = "top-right";
        border-radius = 10;
        border-size = 2;
        padding = "12";
        margin = "16";
        width = 420;
        default-timeout = 5000;
        max-icon-size = 48;
        layer = "overlay";
        "mode=do-not-disturb" = {
          invisible = 1;
        };
        "app-name=hyprland" = {
          default-timeout = 1200;
        };
      };
    };

    services.swayosd.enable = true;
  };
}
