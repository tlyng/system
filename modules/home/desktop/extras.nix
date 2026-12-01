{ config, lib, pkgs, osConfig, ... }:
let
  cfg = config.my.desktopExtras;
in
{
  options.my.desktopExtras.enable = lib.mkEnableOption "wallpaper, night light, polkit agent, GTK/QT bits";

  config = lib.mkIf cfg.enable ({
    services.awww.enable = true;
    systemd.user.services.wallpaper = {
      Unit = {
        Description = "Set wallpaper with awww";
        After = [ "awww.service" ];
        Requires = [ "awww.service" ];
        PartOf = [ config.wayland.systemd.target ];
      };
      Service = {
        Type = "oneshot";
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
        { time = "21:00"; temperature = 4000; }
      ];
    };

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
