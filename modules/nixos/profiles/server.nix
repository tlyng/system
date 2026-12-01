{ config, lib, ... }:
let
  cfg = config.my.profiles.server;
in
{
  options.my.profiles.server.enable = lib.mkEnableOption "an always-on headless machine";

  config = lib.mkIf cfg.enable {
    my.profiles.common.enable = lib.mkDefault true;

    # Console output instead of a splash screen; nobody's watching
    boot.plymouth.enable = lib.mkForce false;
    boot.kernelParams = lib.mkForce [ ];

    # Never suspend
    systemd.sleep.settings.Sleep = {
      AllowSuspend = "no";
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };

    # Remote deploys: nh os switch --target-host root@<host>
    my.user.rootSsh = lib.mkDefault true;
  };
}
