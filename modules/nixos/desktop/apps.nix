{ config, lib, pkgs, ... }:
let
  cfg = config.my.desktop.apps;
in
{
  options.my.desktop.apps.enable = lib.mkEnableOption "desktop applications";

  config = lib.mkIf cfg.enable {
    programs.firefox.enable = true;

    environment.systemPackages = with pkgs; [
      brave
      slack
      discord
      teams-for-linux
      vscode
      obsidian
      imv
      mpv
      zathura
      gnome-calculator
      gnome-disk-utility
    ];
  };
}
