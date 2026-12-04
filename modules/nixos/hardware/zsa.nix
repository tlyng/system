# ZSA keyboards (Voyager, Moonlander, ErgoDox): flashing, Oryx live training, Keymapp.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hardware.zsa;
in
{
  options.my.hardware.zsa.enable = lib.mkEnableOption "ZSA keyboard support";

  config = lib.mkIf cfg.enable {
    # udev rules: lets Keymapp and the browser (Oryx live training, WebHID)
    # talk to the keyboard and its bootloader without root
    hardware.keyboard.zsa.enable = true;

    environment.systemPackages = with pkgs; [
      keymapp # flash firmware, view layers/live layout
      kontroll # CLI for the Keymapp API: switch layers, set RGB from scripts
    ];
  };
}
