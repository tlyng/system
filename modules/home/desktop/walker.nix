{ config, lib, ... }:
let
  cfg = config.my.walker;
in
{
  options.my.walker.enable = lib.mkEnableOption "walker launcher (apps, clipboard, calc, emoji, files)";

  config = lib.mkIf cfg.enable {
    # Elephant is walker's backend (apps, clipboard history, files, calc, ...)
    services.elephant.enable = true;

    services.walker = {
      enable = true;
      systemd.enable = true; # keep it resident so it opens instantly
      settings = {
        close_when_open = true;
        force_keyboard_focus = true;
        providers = {
          default = [
            "desktopapplications"
            "calc"
            "runner"
            "websearch"
          ];
          empty = [ "desktopapplications" ];
          prefixes = [
            {
              prefix = "/";
              provider = "providerlist";
            }
            {
              prefix = ".";
              provider = "files";
            }
            {
              prefix = ":";
              provider = "symbols";
            }
            {
              prefix = "=";
              provider = "calc";
            }
            {
              prefix = "@";
              provider = "websearch";
            }
            {
              prefix = "$";
              provider = "clipboard";
            }
          ];
        };
      };
    };
  };
}
