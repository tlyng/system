{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.desktop.apps;
in
{
  options.my.desktop.apps.enable = lib.mkEnableOption "desktop applications";

  config = lib.mkIf cfg.enable {
    programs.firefox.enable = true;

    environment.systemPackages = with pkgs; [
      google-chrome # default browser (modules/home/desktop/extras.nix)
      brave
      inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default # Zen (Firefox-based)
      slack
      discord
      teams-for-linux
      vscode
      obsidian
      blender
      imv
      mpv
      zathura
      gnome-calculator
      gnome-disk-utility
    ];
  };
}
