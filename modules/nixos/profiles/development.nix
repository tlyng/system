{ config, lib, ... }:
let
  cfg = config.my.profiles.development;
in
{
  options.my.profiles.development.enable = lib.mkEnableOption "development tooling";

  config = lib.mkIf cfg.enable {
    my.dev = {
      tools.enable = lib.mkDefault true;
      flox.enable = lib.mkDefault true;
      virtualisation.enable = lib.mkDefault true;
      ai.enable = lib.mkDefault true;
      ai.ides.enable = lib.mkDefault true;
    };
  };
}
