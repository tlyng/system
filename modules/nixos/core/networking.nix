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
      # 22 is left for Forgejo's git SSH via the cluster gateway. Changing this port
      # again: list old and new together for one deploy, or the deploy loses its
      # connection after the switch.
      ports = [ 2222 ];
      settings.PasswordAuthentication = false;
      # Key-only root login where a host wants remote deploys (my.user.rootSsh)
      settings.PermitRootLogin = if config.my.user.rootSsh then "prohibit-password" else "no";
    };

    # `ssh ripper`, `--target-host root@ripper`: host SSH lives on 2222
    programs.ssh.extraConfig = ''
      Host ripper
        HostName 10.0.1.14
        Port 2222
      Host shredder
        HostName 10.0.1.7
        Port 2222
      Host xps
        HostName 10.0.1.149
        Port 2222
    '';

    services.resolved.enable = true;

    my.user.extraGroups = [ "networkmanager" ];
  };
}
