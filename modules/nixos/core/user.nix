{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.user;
  # Torkel's keys: his own account, and root on hosts that allow remote deploys
  torkelKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM3JFz+6mO9g7T53KBtFz0ve2cLhm3OzB+fM0+lHpR5q me@tlyng.no"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAxbD1eIoKFkwogtwdRBXEFNOQqgxV6Sn3eyHJVCUu1w torkel@shredder"
  ];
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
      default = torkelKeys;
      description = "Public keys allowed to log in as the user.";
    };
    admin = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Member of wheel (sudo).";
    };
    rootSsh = lib.mkEnableOption "root login with SSH keys (for remote deploys)";
    rootSshKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = torkelKeys;
      description = "Keys allowed to log in as root where rootSsh is on (Torkel's, whoever the host's user is).";
    };
  };

  config = {
    programs.zsh.enable = true;

    users.users.${cfg.name} = {
      isNormalUser = true;
      description = cfg.fullName;
      inherit (cfg) initialPassword;
      shell = pkgs.zsh;
      extraGroups =
        lib.optional cfg.admin "wheel"
        ++ [
          "video"
          "audio"
          "input"
        ]
        ++ cfg.extraGroups;
      openssh.authorizedKeys.keys = cfg.sshKeys;
    };

    users.users.root.openssh.authorizedKeys.keys = lib.mkIf cfg.rootSsh cfg.rootSshKeys;

    security.sudo.wheelNeedsPassword = true;
  };
}
