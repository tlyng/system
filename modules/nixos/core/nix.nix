{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.my.nix;
in
{
  options.my.nix.enable = lib.mkEnableOption "nix daemon settings and tooling";

  config = lib.mkIf cfg.enable {
    nixpkgs.config.allowUnfree = true;

    nix = {
      settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        auto-optimise-store = true;
        # trusted-users stays at NixOS's [ "root" ]: trusting wheel would make it
        # root-equivalent through the daemon (arbitrary substituters, unsigned paths)
      };
      # Make `nix run nixpkgs#foo` and <nixpkgs> use the flake's nixpkgs
      registry.nixpkgs.flake = inputs.nixpkgs;
      nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
    };

    # nh handles garbage collection
    programs.nh = {
      enable = true;
      clean.enable = true;
      clean.extraArgs = "--keep-since 14d --keep 10";
    };

    # comma + prebuilt nix-index database
    programs.nix-index-database.comma.enable = true;
    programs.command-not-found.enable = false;

    # Run unpatched dynamic binaries (vscode extensions, downloaded tools, ...)
    programs.nix-ld.enable = true;

    environment.systemPackages = with pkgs; [
      git
      nix-output-monitor
      nvd
      dix # nh runs it on --target-host to diff remote generations
      nixfmt
      nil
    ];
  };
}
