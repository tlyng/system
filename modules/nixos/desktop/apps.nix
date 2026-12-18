{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.desktop.apps;

  # Cycles renders on NVIDIA only when Blender is built with CUDA/OptiX. No binary cache
  # has that build, so ripper compiles it (an hour or more, again after most nixpkgs
  # updates); everyone else gets the cached one.
  blender =
    if config.my.hardware.nvidia.enable then
      pkgs.blender.override { cudaSupport = true; }
    else
      pkgs.blender;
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
      threema-desktop
      vscode
      obsidian
      blender # see above
      obs-studio # recording, devlogs
      imv
      mpv
      zathura
      gnome-calculator
      gnome-disk-utility
    ];
  };
}
