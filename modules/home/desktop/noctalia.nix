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
{ config, lib, pkgs, osConfig, ... }:
let
  cfg = config.my.noctalia;
  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
  wallpaperName = "tokyo-night.png";

  # Community plugins (https://noctalia.dev/plugins): Noctalia fetches them from its
  # community git source when enabled and keeps them updated (plugins.auto_update).
  # The bar widgets are placed below; plugin settings live in Settings -> Plugins.
  lunarWorkspaces = "yuki/lunar-workspaces";
  overview = "omerfuyar/overview";
  terminalWidgets = "faminec/terminal-widgets";
  claudeSessions = "lfdominguez/claude-sessions";
  spotifyMedia = "azokyen/spotify-media";

  # Commands the plugins call (Noctalia runs with the session PATH)
  pluginPackages = with pkgs; [
    socat # lunar-workspaces: instant Hyprland workspace events
    imagemagick # lunar-workspaces: animated gif icons
    grim # overview: window previews
    # claude-sessions (also jq, tmux, kitty: installed elsewhere)
    curl
    xdg-utils
    # terminal-widgets: kitty runs these in floating windows; python + Pillow for
    # the card previews (the same python3 as the dev one, plus Pillow)
    (lib.hiPrio (python3.withPackages (ps: [ ps.pillow ])))
    cava
    cbonsai
    unimatrix
    pipes
    lavat
    btop
    # spotify-media: starts Spotify through `spotify-launcher` (Arch's name)
    (writeShellScriptBin "spotify-launcher" ''exec spotify "$@"'')
  ];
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
        plugins.enabled = [
          lunarWorkspaces
          overview
          terminalWidgets
          claudeSessions
          spotifyMedia
        ];
        # Noctalia's default bar with the plugin widgets: lunar-workspaces replaces
        # the workspace indicator, spotify-media the media widget
        bar.default = {
          start = [
            "launcher"
            "wallpaper"
            "${lunarWorkspaces}:lunar_workspaces"
            "${overview}:widget"
            "${terminalWidgets}:launcher"
          ];
          center = [ "clock" ];
          end = [
            "${claudeSessions}:bar"
            "${spotifyMedia}:bar"
            "tray"
            "notifications"
            "clipboard"
            "network"
            "bluetooth"
            "volume"
            "brightness"
            "battery"
            "control-center"
            "session"
          ];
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

    home.packages = pluginPackages;

    # The Stylix image, also in the picker
    home.file."Pictures/Wallpapers/${wallpaperName}".source = osConfig.stylix.image;
  };
}
