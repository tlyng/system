# Caelestia (https://github.com/caelestia-dots/shell): a Quickshell desktop shell, bar,
# launcher, notifications, OSD, lock screen, idle and wallpaper in one program.
# Chosen per host with my.desktop.hyprland.shell; the Hyprland binds follow it
# (vars.shell, see hyprland/binds.lua).
#
# Colours: Stylix stays in charge of GTK, Qt, terminals and Hyprland; the CLI's own
# theming of those is switched off below. The shell itself takes its Material You
# scheme from the wallpaper (the same Tokyo Night image).
{
  config,
  lib,
  pkgs,
  osConfig,
  inputs,
  ...
}:
let
  cfg = config.my.caelestia;
  wallpaper = osConfig.stylix.image;
  # Caelestia's default folder; its picker searches it recursively (the cloned
  # collection from desktopExtras lives in a subfolder)
  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
  wallpaperName = "tokyo-night.png";
in
{
  imports = [ inputs.caelestia-shell.homeManagerModules.default ];

  options.my.caelestia.enable = lib.mkEnableOption "Caelestia desktop shell" // {
    default = osConfig.my.desktop.hyprland.enable && osConfig.my.desktop.hyprland.shell == "caelestia";
  };

  config = lib.mkIf cfg.enable {
    programs.caelestia = {
      enable = true;
      systemd.enable = true; # runs on hyprland-session.target

      settings = {
        general = {
          apps = {
            terminal = [ "ghostty" ];
            audio = [ "pavucontrol" ];
            playback = [ "mpv" ];
            explorer = [ "nautilus" ];
          };
          # Same as Noctalia: lock after 10 min, panel off a minute later (OLED
          # burn-in), lock before sleep
          idle = {
            lockBeforeSleep = true;
            inhibitWhenAudio = true;
            timeouts = [
              {
                timeout = 600;
                idleAction = "lock";
              }
              {
                timeout = 660;
                idleAction = "dpms off";
                returnAction = "dpms on";
              }
            ];
          };
        };
        services.sensorUnits = "Celsius";
        # The defaults assume other tools (`logout`, `hibernate`); Hyprland uses the
        # Lua dispatcher syntax
        session.commands = {
          logout = [
            "hyprctl"
            "dispatch"
            "hl.dsp.exit()"
          ];
          shutdown = [
            "systemctl"
            "poweroff"
          ];
          hibernate = [
            "systemctl"
            "hibernate"
          ];
          reboot = [
            "systemctl"
            "reboot"
          ];
        };
        paths.wallpaperDir = wallpaperDir;
      };

      cli = {
        enable = true;
        # Leave GTK/Qt/terminals/Hyprland and other apps to Stylix; only fuzzel
        # (clipboard/emoji picker, not themed by Stylix here) follows the shell
        settings.theme = {
          enableTerm = false;
          enableHypr = false;
          enableDiscord = false;
          enableSpicetify = false;
          enablePandora = false;
          enableFuzzel = true;
          enableBtop = false;
          enableNvtop = false;
          enableHtop = false;
          enableGtk = false;
          enableQt = false;
          enableWarp = false;
          enableChromium = false;
          enableZed = false;
          enableCava = false;
        };
      };
    };

    # The Stylix image, also the starting wallpaper
    home.file."Pictures/Wallpapers/${wallpaperName}".source = wallpaper;
    systemd.user.services.caelestia-wallpaper = {
      Unit = {
        Description = "Initial Caelestia wallpaper and colour scheme";
        After = [ "caelestia.service" ];
        Requires = [ "caelestia.service" ];
        PartOf = [ "caelestia.service" ];
      };
      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStartPre = "${pkgs.coreutils}/bin/sleep 2";
        # Wallpaper: only while the shell still shows nothing or its built-in
        # default, so a wallpaper picked in the shell sticks.
        # Scheme: once per user, switch from the CLI's default (catppuccin mocha,
        # dark only) to `dynamic`, generated from the wallpaper (light and dark).
        ExecStart = toString (
          pkgs.writeShellScript "caelestia-initial-setup" ''
            caelestia=${lib.getExe' config.programs.caelestia.cli.package "caelestia"}
            state="''${XDG_STATE_HOME:-$HOME/.local/state}/caelestia"
            current=$(cat "$state/wallpaper/path.txt" 2>/dev/null || true)
            case "$current" in
              "" | */share/caelestia-shell/assets/*)
                $caelestia wallpaper -f ${wallpaperDir}/${wallpaperName} ;;
            esac
            if [ ! -e "$state/.nix-scheme-dynamic" ]; then
              $caelestia scheme set -n dynamic && touch "$state/.nix-scheme-dynamic"
            fi
          ''
        );
      };
      Install.WantedBy = [ "caelestia.service" ];
    };

    # Clipboard history for `caelestia clipboard` (SUPER V)
    services.cliphist = {
      enable = true;
      allowImages = true;
    };

    fonts.fontconfig.enable = true;
    home.packages = with pkgs; [
      # fonts the shell's default config uses
      material-symbols
      rubik
      nerd-fonts.caskaydia-cove
      # tools the shell and CLI call
      fuzzel
      swappy
      lm_sensors
      pavucontrol
    ];
  };
}
