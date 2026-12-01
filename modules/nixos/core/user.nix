{ config, lib, pkgs, ... }:
let
  cfg = config.my.user;
in
{
  options.my.user = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "torkel";
    };
    fullName = lib.mkOption {
      type = lib.types.str;
      default = "Torkel Lyng";
    };
    email = lib.mkOption {
      type = lib.types.str;
      default = "torkel.lyng@gmail.com";
    };
    initialPassword = lib.mkOption {
      type = lib.types.str;
      default = "changeme";
      description = "Only used when the account is first created. Change it with passwd.";
    };
    extraGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    sshKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM3JFz+6mO9g7T53KBtFz0ve2cLhm3OzB+fM0+lHpR5q me@tlyng.no"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAxbD1eIoKFkwogtwdRBXEFNOQqgxV6Sn3eyHJVCUu1w torkel@shredder"
      ];
      description = "Public keys allowed to log in as the user (and as root where a host enables rootSsh).";
    };
    rootSsh = lib.mkEnableOption "root login with the user's SSH keys (for remote deploys)";
  };

  config = {
    programs.zsh.enable = true;

    users.users.${cfg.name} = {
      isNormalUser = true;
      description = cfg.fullName;
      inherit (cfg) initialPassword;
      shell = pkgs.zsh;
      extraGroups = [ "wheel" "video" "audio" "input" ] ++ cfg.extraGroups;
      openssh.authorizedKeys.keys = cfg.sshKeys;
    };

    users.users.root.openssh.authorizedKeys.keys = lib.mkIf cfg.rootSsh cfg.sshKeys;

    security.sudo.wheelNeedsPassword = true;
  };
}
