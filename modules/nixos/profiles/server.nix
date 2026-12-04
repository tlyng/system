{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.profiles.server;
in
{
  options.my.profiles.server.enable = lib.mkEnableOption "an always-on headless machine";

  config = lib.mkIf cfg.enable {
    my.profiles.common.enable = lib.mkDefault true;

    # Console output instead of a splash screen; nobody's watching
    boot.plymouth.enable = lib.mkForce false;

    # LTS kernel (nixpkgs' default package set tracks the newest LTS) instead of
    # core/boot.nix's latest: fewer regressions on an unattended box, and
    # out-of-tree modules (legacy NVIDIA, Kata) keep building
    boot.kernelPackages = pkgs.linuxPackages;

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
