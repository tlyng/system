{ config, lib, pkgs, osConfig, ... }:
let
  cfg = config.my.desktopExtras;
  classicShell = osConfig.my.desktop.hyprland.shell == "classic";
  nightTemperature = 4000;

  # SUPER ALT N. hyprsunset keeps reporting the stored temperature after
  # `identity`, so the toggle remembers its own state; the schedule below still
  # takes over at the next profile change (07:00 / 21:00).
  nightlightToggle = pkgs.writeShellScriptBin "nightlight-toggle" ''
    state="''${XDG_RUNTIME_DIR:-/tmp}/nightlight-off"
    if [ -e "$state" ]; then
      hyprctl hyprsunset temperature ${toString nightTemperature} >/dev/null && rm -f "$state"
      msg="on (${toString nightTemperature} K)"
    else
      hyprctl hyprsunset identity >/dev/null && touch "$state"
      msg="off"
    fi
    notify-send -a hyprsunset -t 1200 -h string:x-canonical-private-synchronous:nightlight "Night light" "$msg"
  '';
in
{
  options.my.desktopExtras.enable = lib.mkEnableOption "wallpaper, night light, polkit agent, GTK/QT bits";

  config = lib.mkIf cfg.enable ({
    # Wallpaper via awww with the classic shell; Caelestia draws its own
    services.awww.enable = classicShell;
    systemd.user.services.wallpaper = lib.mkIf classicShell {
      Unit = {
        Description = "Set wallpaper with awww";
        After = [ "awww.service" ];
        Requires = [ "awww.service" ];
        PartOf = [ config.wayland.systemd.target ];
      };
      Service = {
        Type = "oneshot";
        # Stay "active" so home-manager restarts it when the image (ExecStart) changes
        RemainAfterExit = true;
        ExecStartPre = "${pkgs.coreutils}/bin/sleep 1";
        ExecStart = "${lib.getExe' pkgs.awww "awww"} img --transition-type grow --transition-pos center ${osConfig.stylix.image}";
      };
      # Start whenever awww starts; WantedBy the session target would order us
      # before it, while awww is ordered after it -> cycle
      Install.WantedBy = [ "awww.service" ];
    };

    services.hyprpolkitagent.enable = true;

    services.hyprsunset = {
      enable = true;
      settings.profile = [
        { time = "07:00"; identity = true; }
        { time = "21:00"; temperature = nightTemperature; }
      ];
    };

    home.packages = [ nightlightToggle ];

    services.playerctld.enable = true;
    services.udiskie.enable = true;

    xdg.userDirs = {
      enable = true;
      createDirectories = true;
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = "brave-browser.desktop";
        "x-scheme-handler/http" = "brave-browser.desktop";
        "x-scheme-handler/https" = "brave-browser.desktop";
        "inode/directory" = "org.gnome.Nautilus.desktop";
        "application/pdf" = "org.pwmt.zathura.desktop";
        "image/png" = "imv.desktop";
        "image/jpeg" = "imv.desktop";
        "video/mp4" = "mpv.desktop";
      };
    };

    gtk.enable = true;
    qt.enable = true;
  }
  # awww draws the wallpaper; stop stylix from also starting hyprpaper.
  # stylix's home-manager options only exist on hosts where stylix is enabled.
  // lib.optionalAttrs osConfig.stylix.enable {
    stylix.targets.hyprland.hyprpaper.enable = false;
  });
}
