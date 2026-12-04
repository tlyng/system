{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.fonts;
in
{
  options.my.fonts.enable = lib.mkEnableOption "fonts";

  config = lib.mkIf cfg.enable {
    fonts.fontconfig.enable = true;
    fonts.packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      nerd-fonts.caskaydia-mono
      nerd-fonts.symbols-only
      inter
      noto-fonts
      noto-fonts-color-emoji
      font-awesome
    ];
  };
}
