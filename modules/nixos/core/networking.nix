{ config, lib, ... }:
let
  cfg = config.my.networking;
in
{
  options.my.networking.enable = lib.mkEnableOption "NetworkManager networking";

  config = lib.mkIf cfg.enable {
    networking.networkmanager.enable = true;
    networking.firewall.enable = true;
    networking.hosts."127.0.0.1" = [ "local.test" ];

    services.openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
      # Key-only root login where a host wants remote deploys (my.user.rootSsh)
      settings.PermitRootLogin = if config.my.user.rootSsh then "prohibit-password" else "no";
    };

    services.resolved.enable = true;

    my.user.extraGroups = [ "networkmanager" ];
  };
}
