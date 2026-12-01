{ config, lib, ... }:
let
  cfg = config.my.locale;
in
{
  options.my.locale = {
    enable = lib.mkEnableOption "locale, timezone and keyboard settings";
    timeZone = lib.mkOption {
      type = lib.types.str;
      default = "Europe/Oslo";
    };
    kbLayout = lib.mkOption {
      type = lib.types.str;
      default = "us,no";
      description = "XKB layouts, also used by Hyprland.";
    };
    kbOptions = lib.mkOption {
      type = lib.types.str;
      default = "caps:escape,grp:alt_shift_toggle";
    };
  };

  config = lib.mkIf cfg.enable {
    time.timeZone = cfg.timeZone;

    i18n.defaultLocale = "en_US.UTF-8";
    i18n.extraLocaleSettings = {
      LC_TIME = "nb_NO.UTF-8";
      LC_MEASUREMENT = "nb_NO.UTF-8";
      LC_MONETARY = "nb_NO.UTF-8";
      LC_PAPER = "nb_NO.UTF-8";
    };

    services.xserver.xkb = {
      layout = cfg.kbLayout;
      options = cfg.kbOptions;
    };
    console.useXkbConfig = true;
  };
}
