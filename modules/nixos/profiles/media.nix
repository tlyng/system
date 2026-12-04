{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.profiles.media;
in
{
  options.my.profiles.media.enable = lib.mkEnableOption "media apps";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      spotify
      spotify-player
      freetube
      obs-studio
      gimp
    ];
  };
}
