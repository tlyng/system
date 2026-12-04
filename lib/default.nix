{ inputs }:
{
  # Build a NixOS system from hosts/<hostname> plus every shared module.
  mkHost =
    {
      hostname,
      system ? "x86_64-linux",
      extraModules ? [ ],
    }:
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit inputs hostname; };
      modules = [
        inputs.home-manager.nixosModules.home-manager
        inputs.disko.nixosModules.disko
        inputs.stylix.nixosModules.stylix
        inputs.nix-index-database.nixosModules.nix-index
        ../modules/nixos
        ../hosts/${hostname}
        { networking.hostName = hostname; }
      ]
      ++ extraModules;
    };
}
