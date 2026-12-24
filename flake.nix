{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    import-tree.url = "github:vic/import-tree";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs:
    let
      inherit (inputs) flake-parts nixpkgs import-tree;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        (import-tree
          # Filters for imports
          (i: i.filterNot (nixpkgs.lib.hasPrefix "/."))
          (i: i.filterNot (nixpkgs.lib.hasInfix "flake.nix"))
          ./.
        )
      ];
    };
}
