{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.desktop.greetd;
in
{
  options.my.desktop.greetd.enable = lib.mkEnableOption "greetd + tuigreet login";

  config = lib.mkIf cfg.enable {
    services.greetd = {
      enable = true;
      settings.default_session = {
        command = "${lib.getExe pkgs.tuigreet} --time --remember --remember-session --asterisks --cmd start-hyprland";
        user = "greeter";
      };
    };

    # Keep boot messages from scribbling over tuigreet
    systemd.services.greetd.serviceConfig = {
      Type = "idle";
      StandardError = "journal";
      TTYReset = true;
      TTYVHangup = true;
      TTYVTDisallocate = true;
    };
  };
}
