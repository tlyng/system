{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hardware.audio;
in
{
  options.my.hardware.audio.enable = lib.mkEnableOption "PipeWire audio";

  config = lib.mkIf cfg.enable {
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    environment.systemPackages = with pkgs; [
      pavucontrol
      pulsemixer
      wiremix
      easyeffects
    ];
  };
}
