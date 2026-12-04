{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.dev.flox;
in
{
  options.my.dev.flox.enable = lib.mkEnableOption "Flox";

  config = lib.mkIf cfg.enable {
    nix.settings = {
      extra-substituters = [ "https://cache.flox.dev" ];
      extra-trusted-public-keys = [
        "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
        "floxhub-1:0QOAlcobcEvq1mqEf4qAYCaWnTTOXpyoRv/PmqfSixM="
      ];
    };

    environment.systemPackages = [
      inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
