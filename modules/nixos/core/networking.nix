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
      settings.PermitRootLogin = "no";
    };

    services.resolved.enable = true;

    my.user.extraGroups = [ "networkmanager" ];
  };
}
