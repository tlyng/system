{ config, lib, ... }:
let
  cfg = config.my.lock;
in
{
  options.my.lock.enable = lib.mkEnableOption "hyprlock + hypridle";

  config = lib.mkIf cfg.enable {
    programs.hyprlock = {
      enable = true;
      settings = {
        general = {
          hide_cursor = true;
          ignore_empty_input = true;
        };
        animations.enabled = true;
        background = lib.mkForce [
          {
            path = "screenshot";
            blur_passes = 3;
            blur_size = 8;
            brightness = 0.6;
          }
        ];
        label = [
          {
            text = "$TIME";
            font_size = 96;
            position = "0, 200";
            halign = "center";
            valign = "center";
          }
          {
            text = ''cmd[update:60000] date +"%A %d. %B"'';
            font_size = 22;
            position = "0, 100";
            halign = "center";
            valign = "center";
          }
        ];
        input-field = lib.mkForce [
          {
            size = "360, 56";
            position = "0, -40";
            halign = "center";
            valign = "center";
            outline_thickness = 2;
            rounding = 12;
            fade_on_empty = false;
            placeholder_text = "Password";
            dots_center = true;
          }
        ];
      };
    };

    services.hypridle = {
      enable = true;
      settings = {
        general = {
          lock_cmd = "pidof hyprlock || hyprlock";
          before_sleep_cmd = "loginctl lock-session";
          after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
        };
        listener = [
          {
            timeout = 600;
            on-timeout = "loginctl lock-session";
          }
          {
            # OLED: blank the panel soon after locking to avoid burn-in
            timeout = 660;
            on-timeout = "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'";
            on-resume = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
          }
        ];
      };
    };
  };
}
