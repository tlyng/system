# USB/wireless gaming headsets.
# - headsetcontrol: battery, sidetone, lights, EQ for many headsets
# - Linux Arctis Manager (SteelSeries Arctis): ChatMix (Game/Chat sinks driven by
#   the base-station dial), headset settings, status over D-Bus, tray app.
#   Its daemon takes over the headset's control interface, so headsetcontrol
#   can't talk to an Arctis while it runs; waybar reads the daemon instead.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hardware.headset;
  arctis = pkgs.callPackage ../../../pkgs/linux-arctis-manager { };
in
{
  options.my.hardware.headset = {
    enable = lib.mkEnableOption "headsetcontrol (battery in waybar, sidetone, EQ)";
    arctis.enable = lib.mkEnableOption "Linux Arctis Manager (ChatMix dial, settings, tray)";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        services.udev.packages = [ pkgs.headsetcontrol ];
        environment.systemPackages = [ pkgs.headsetcontrol ];
      }

      (lib.mkIf cfg.arctis.enable {
        services.udev.packages = [ arctis ];
        environment.systemPackages = [ arctis ];

        # Unit name matches what lam-gui expects
        systemd.user.services.arctis-manager = {
          description = "Arctis Manager daemon (ChatMix, headset settings)";
          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          after = [
            "graphical-session.target"
            "pipewire-pulse.service"
          ];
          startLimitIntervalSec = 60;
          startLimitBurst = 5;
          serviceConfig = {
            ExecStart = lib.getExe' arctis "lam-daemon";
            Restart = "on-failure";
            RestartSec = 5;
          };
        };

        systemd.user.services.arctis-manager-tray = {
          description = "Arctis Manager tray icon";
          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          after = [
            "graphical-session.target"
            "tray.target"
            "arctis-manager.service"
          ];
          serviceConfig = {
            # --no-enforce-systemd: don't let it write its own unit into ~/.config
            ExecStart = "${lib.getExe' arctis "lam-gui"} --systray --no-enforce-systemd";
            Restart = "on-failure";
            RestartSec = 5;
          };
        };
      })
    ]
  );
}
