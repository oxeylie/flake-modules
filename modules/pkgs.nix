{
  flake.flakeModules.pkgs =
    {
      self,
      inputs,
      lib,
      config,
      ...
    }:
    let
      inherit (lib) mkOption types composeManyExtensions;
      nixpkgs = {
        config.allowUnfree = true;
        overlays = [ self.overlays.default ];
      };
    in
    {
      options.overlays = mkOption {
        type = types.listOf types.raw;
        default = [ ];
        description = "Overlays for pkgs in flake";
      };

      config = {
        flake.overlays.default = composeManyExtensions config.overlays;

        perSystem =
          { system, ... }:
          let
            pkgs = import inputs.nixpkgs (nixpkgs // { inherit system; });
          in
          {
            legacyPackages = pkgs;
            _module.args.pkgs = pkgs;
          };

        flake.modules.generic.pkgs = { inherit nixpkgs; };
      };
    };
}
