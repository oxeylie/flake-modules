{
  flake.flakeModules.vms =
    {
      self,
      inputs,
      lib,
      ...
    }:
    let
      inherit (lib) foldl' recursiveUpdate mapAttrsToList;
      mergeAttrsList = foldl' recursiveUpdate { };

      mkGenericVMModule =
        hostSystem:
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          inherit (lib) mkOption types;
          hostPkgs = inputs.nixpkgs.legacyPackages.${hostSystem};
          isCrossArch =
            pkgs.stdenv.hostPlatform.parsed.cpu.name != hostPkgs.stdenv.hostPlatform.parsed.cpu.name;
          cfg = config.vm.passwordOverride;
        in
        {
          options.vm.passwordOverride = {
            users = mkOption {
              type = lib.types.attrsOf (
                lib.types.submodule {
                  password = mkOption {
                    type = types.nonEmptyStr;
                    default = "password";
                    description = "User password inside the vm";
                  };
                }
              );
              default = { };
              description = "Users whose password will be overriden inside the vm for convenience";
            };
          };

          config = {
            virtualisation.vmVariant = {
              boot.loader.grub.enable = lib.mkDefault false;

              users.users = lib.mapAttrs (name: override: {
                hashedPasswordFile = lib.mkForce null;
                initialPassword = override.password;
              }) cfg.users;

              virtualisation.host.pkgs = inputs.nixpkgs.legacyPackages.${hostSystem};
              virtualisation.memorySize = 4096;
              virtualisation.cores = 4;
              virtualisation.qemu.options = lib.mkIf isCrossArch [
                "-machine q35,accel=tcg"
                "-cpu max"
              ];
            };
          };
        };

      mkSpecializedVMModule =
        system:
        {
          "aarch64-darwin".virtualisation.vmVariant.virtualisation.qemu.options = [
            "-device virtio-gpu-pci,xres=1920,yres=1080"
            "-display cocoa"
            "-device qemu-xhci"
            "-device usb-kbd"
            "-device usb-tablet"
          ];
          "aarch64-linux".virtualisation.vmVariant.virtualisation.qemu.options = [
            "-device virtio-gpu-gl-pci,xres=1920,yres=1080"
            "-display gtk,gl=on"
            "-device qemu-xhci"
            "-device usb-kbd"
            "-device usb-tablet"
          ];
        }
        .${system};

      mkVMPkg =
        systemConfig: hostSystem:
        (systemConfig.extendModules {
          modules = [
            (mkGenericVMModule hostSystem)
            (mkSpecializedVMModule hostSystem)
          ];
        }).config.system.build.vm;

      mkVMSystems = configName: systemConfig: {
        aarch64-linux."${configName}-vm" = mkVMPkg systemConfig "aarch64-linux";
        aarch64-darwin."${configName}-vm" = mkVMPkg systemConfig "aarch64-darwin";
      };

      mkVMsForConfigurations =
        systemConfigurations: mergeAttrsList (mapAttrsToList mkVMSystems systemConfigurations);
    in
    {
      flake.packages = mkVMsForConfigurations self.nixosConfigurations;
    };
}
