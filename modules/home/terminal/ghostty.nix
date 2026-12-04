{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.terminal;
in
{
  options.my.terminal.enable = lib.mkEnableOption "ghostty (default) and kitty";

  config = lib.mkIf cfg.enable {
    programs.ghostty = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        window-padding-x = 12;
        window-padding-y = 8;
        window-decoration = false;
        confirm-close-surface = false;
        cursor-style = "block";
        shell-integration-features = "no-cursor";
        gtk-single-instance = true;
      };
    };

    programs.kitty.enable = true;
  };
}
