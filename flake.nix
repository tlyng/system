{
  description = "tlyng's NixOS systems";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Intentionally not following nixpkgs so we hit cache.flox.dev
    flox.url = "github:flox/flox/v1.9.1";

    # AI coding agents, updated daily. Not following nixpkgs so we hit cache.numtide.com
    llm-agents.url = "github:numtide/llm-agents.nix";

    # Hardware quirks per laptop/board model (xps: Dell XPS 15 9500)
    nixos-hardware.url = "github:NixOS/nixos-hardware";

    # Caelestia: Quickshell-based desktop shell (bar, launcher, notifications, lock,
    # idle, wallpaper). Built locally either way (git Quickshell isn't cached).
    caelestia-shell = {
      url = "github:caelestia-dots/shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Zen browser (not in nixpkgs): community flake, packages the upstream release
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # Rex (Superlogical): terminal multiplexer server, reached from the Rex apps
    # (iOS/macOS). Closed source; Superlogical's flake packages the release binary.
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      lib = import ./lib { inherit inputs; };
    in
    {
      nixosConfigurations = {
        shredder = lib.mkHost {
          hostname = "shredder";
          system = "x86_64-linux";
        };
        ripper = lib.mkHost {
          hostname = "ripper";
          system = "x86_64-linux";
        };
        xps = lib.mkHost {
          hostname = "xps";
          system = "x86_64-linux";
        };
      };

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
    };
}
