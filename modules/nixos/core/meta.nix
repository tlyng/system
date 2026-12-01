# Facts about the machine/repo that other modules (and home-manager) read
{ config, lib, ... }:
{
  options.my = {
    repoPath = lib.mkOption {
      type = lib.types.str;
      default = "/home/${config.my.user.name}/src/github.com/tlyng/system";
      description = "Where this flake is checked out. Configs that should stay editable are symlinked from here.";
    };
    isVM = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "True inside `build-vm`, where the repo isn't checked out.";
    };
  };
}
