{ lib, ... }:
let
  inherit (lib) mkOption types mapAttrs;
  mkModuleWithKey = name: module: {
    key = "flake-modules-${name}";
    imports = [ module ];
  };
in
{
  options.flake.flakeModules = mkOption {
    type = types.lazyAttrsOf types.raw;
    default = { };
    apply = mapAttrs mkModuleWithKey;
  };
}
