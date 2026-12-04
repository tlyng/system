{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  user = config.my.user;
in
{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    extraSpecialArgs = { inherit inputs; };
    sharedModules = [ ../../home ];
    users.${user.name} = import ../../../home/${user.name}.nix;
  };

  # The standalone CLI is handy for `home-manager news` and experiments
  environment.systemPackages = [ pkgs.home-manager ];
}
