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
{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = config.my.noctalia;
  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
  wallpaperName = "tokyo-night.png";

  # Community plugins (https://noctalia.dev/plugins): Noctalia fetches them from its
  # community git source when enabled. Background updates are off (plugins.auto_update
  # below): third-party code shouldn't change under us unpinned; update on purpose with
  # `noctalia msg plugins update community`.
  # The bar widgets are placed below; plugin settings live in Settings -> Plugins.
  overview = "omerfuyar/overview";
  claudeSessions = "lfdominguez/claude-sessions";
  spotifyMedia = "azokyen/spotify-media";

  # Commands the plugins call (Noctalia runs with the session PATH)
  pluginPackages = with pkgs; [
    grim # overview: window previews
    # claude-sessions (also jq, tmux, kitty: installed elsewhere)
    curl
    xdg-utils
    # spotify-media: starts Spotify through `spotify-launcher` (Arch's name)
    (writeShellScriptBin "spotify-launcher" ''exec spotify "$@"'')
  ];
in
{
  options.my.noctalia.enable = lib.mkEnableOption "Noctalia desktop shell" // {
    default = osConfig.my.desktop.hyprland.enable && osConfig.my.desktop.hyprland.shell == "noctalia";
  };

  # Stylix's home-manager options only exist where Stylix is on (not on servers);
  # optionalAttrs, not mkIf: mkIf still needs the option to exist
  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.optionalAttrs osConfig.stylix.enable {
        stylix.targets.noctalia = {
          colors.enable = false;
          polarity.enable = false;
        };
      })
      {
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
            plugins = {
              enabled = [
                overview
                claudeSessions
                spotifyMedia
              ];
              auto_update = "none";
            };
            # Noctalia's default bar with the plugin widgets; spotify-media replaces the
            # media widget
            bar.default = {
              start = [
                "launcher"
                "wallpaper"
                "workspaces"
                "${overview}:widget"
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
            # Same as Caelestia: lock after 10 min, panel off a minute later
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

        home.packages = pluginPackages;

        # The Stylix image, also in the picker
        home.file."Pictures/Wallpapers/${wallpaperName}".source = osConfig.stylix.image;
      }
    ]
  );
}
