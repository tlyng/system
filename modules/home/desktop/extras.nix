{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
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
  options.my.desktopExtras = {
    enable = lib.mkEnableOption "wallpaper, night light, polkit agent, GTK/QT bits";
    # Git repos of wallpapers, cloned (shallow) into ~/Pictures/Wallpapers/<name> at
    # login and fast-forwarded on later logins. Cloned, not in the Nix store: they
    # are large (mylinuxforwork/wallpaper is ~1 GB) and per user.
    wallpaperRepos = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        mylinuxforwork = "https://github.com/mylinuxforwork/wallpaper";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    {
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

      systemd.user.services.wallpaper-repos = lib.mkIf (cfg.wallpaperRepos != { }) {
        Unit.Description = "Clone/update wallpaper collections in ~/Pictures/Wallpapers";
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe (
            pkgs.writeShellApplication {
              name = "wallpaper-repos";
              runtimeInputs = [ pkgs.git ];
              text = ''
                base="$HOME/Pictures/Wallpapers"
                mkdir -p "$base"
                ${lib.concatMapStrings (name: ''
                  dir="$base/${name}"
                  if [ -d "$dir/.git" ]; then
                    git -C "$dir" pull --ff-only --depth 1 -q
                  else
                    rm -rf "$dir.tmp" # leftover from an interrupted clone
                    git clone --depth 1 -q ${lib.escapeShellArg cfg.wallpaperRepos.${name}} "$dir.tmp"
                    mv "$dir.tmp" "$dir"
                  fi
                '') (lib.attrNames cfg.wallpaperRepos)}
              '';
            }
          );
          # No network yet at login (Wi-Fi): try again
          Restart = "on-failure";
          RestartSec = 60;
          Nice = 10;
        };
        Install.WantedBy = [ "default.target" ];
      };

      services.hyprpolkitagent.enable = true;

      services.hyprsunset = {
        enable = true;
        settings.profile = [
          {
            time = "07:00";
            identity = true;
          }
          {
            time = "21:00";
            temperature = nightTemperature;
          }
        ];
      };

      home.packages = [ nightlightToggle ];

      services.playerctld.enable = true;
      services.udiskie.enable = true;

      xdg.userDirs = {
        enable = true;
        createDirectories = true;
      };

      # Sober (games profile, Flatpak) shows up as "Roblox" in the app launcher: a copy
      # of its entry under the same ID in ~/.local/share/applications wins over
      # Flatpak's exported one (which comes before system packages in XDG_DATA_DIRS)
      xdg.dataFile."applications/org.vinegarhq.Sober.desktop" =
        lib.mkIf
          (
            osConfig.my.profiles.games.enable
            && lib.elem "org.vinegarhq.Sober" osConfig.my.profiles.games.flatpaks
          )
          {
            text = ''
              [Desktop Entry]
              Type=Application
              Name=Roblox
              GenericName=Roblox Player (Sober)
              Comment=Play, chat & explore on Roblox
              Icon=org.vinegarhq.Sober
              Keywords=roblox;sober;vinegar;game;gaming;social;experience;launcher;
              MimeType=x-scheme-handler/roblox;x-scheme-handler/roblox-player;
              Categories=Game;
              Terminal=false
              PrefersNonDefaultGPU=true
              SingleMainWindow=true
              Exec=flatpak run --branch=stable --arch=x86_64 --command=sober --file-forwarding org.vinegarhq.Sober -- @@u %u @@
              Actions=open-settings;
              X-Flatpak=org.vinegarhq.Sober

              [Desktop Action open-settings]
              Name=Settings
              Exec=flatpak run --branch=stable --arch=x86_64 --command=sober org.vinegarhq.Sober config
            '';
          };

      xdg.mimeApps = {
        enable = true;
        defaultApplications = {
          "text/html" = "google-chrome.desktop";
          "application/xhtml+xml" = "google-chrome.desktop";
          "x-scheme-handler/http" = "google-chrome.desktop";
          "x-scheme-handler/https" = "google-chrome.desktop";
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
    }
  );
}
