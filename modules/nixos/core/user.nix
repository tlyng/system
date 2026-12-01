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
  };

  config = {
    programs.zsh.enable = true;

    users.users.${cfg.name} = {
      isNormalUser = true;
      description = cfg.fullName;
      inherit (cfg) initialPassword;
      shell = pkgs.zsh;
      extraGroups = [ "wheel" "video" "audio" "input" ] ++ cfg.extraGroups;
    };

    security.sudo.wheelNeedsPassword = true;
  };
}
