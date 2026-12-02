# Noctalia (https://noctalia.dev): a Wayland desktop shell, bar, launcher,
# notifications, OSD, clipboard history, lock screen, idle and wallpaper in one
# program (like Caelestia). Chosen per host with my.desktop.hyprland.shell; the
# Hyprland binds follow it (vars.shell, see hyprland/binds.lua). Keybinds call
# `noctalia msg <command>` (list: `noctalia msg --help`).
#
# The settings below go to ~/.config/noctalia/config.toml (read-only). Changes made
# in the settings window are saved to settings.toml and layered on top.
#
# Colours: Stylix's Noctalia target sets fonts, opacity and the starting wallpaper
# (the Stylix image); its colours are off, so the shell's scheme comes from the
# wallpaper (Material You), like Caelestia's dynamic scheme.
{ config, lib, osConfig, ... }:
let
  cfg = config.my.noctalia;
  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
  wallpaperName = "tokyo-night.png";
in
{
  options.my.noctalia.enable = lib.mkEnableOption "Noctalia desktop shell";

  config = lib.mkIf cfg.enable {
    programs.noctalia = {
      enable = true;
      systemd.enable = true; # on graphical-session.target

      settings = {
        theme = {
          mode = "dark";
          source = "wallpaper";
        };
        wallpaper = {
          # Searched recursively: includes the cloned collection from desktopExtras
          directory = wallpaperDir;
        };
        # Same as the other shells: lock after 10 min, panel off a minute later
        # (OLED burn-in). Locking before suspend is on by default.
        idle.behavior = {
          lock = {
            timeout = 600;
            action = "lock";
            enabled = true;
          };
          screen-off = {
            timeout = 660;
            action = "screen_off";
            enabled = true;
          };
        };
      };
    };

    stylix.targets.noctalia = {
      colors.enable = false;
      polarity.enable = false;
    };

    # The Stylix image, also in the picker
    home.file."Pictures/Wallpapers/${wallpaperName}".source = osConfig.stylix.image;
  };
}
