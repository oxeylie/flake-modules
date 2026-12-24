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
          hostPkgs = inputs.nixpkgs.legacyPackages.${hostSystem};
          isCrossArch =
            pkgs.stdenv.hostPlatform.parsed.cpu.name != hostPkgs.stdenv.hostPlatform.parsed.cpu.name;
        in
        {
          imports = [ self.modules.generic.sys-conf ];

          virtualisation.vmVariant = {
            fileSystems."/" = lib.mkDefault {
              device = "/dev/disk/by-label/nixos";
              fsType = "ext4";
            };

            boot.loader.grub.enable = lib.mkDefault false;

            users.users.${config.sys.main-user} = {
              hashedPasswordFile = lib.mkForce null;
              initialPassword = "password";
            };

            virtualisation.host.pkgs = inputs.nixpkgs.legacyPackages.${hostSystem};
            virtualisation.memorySize = 4096;
            virtualisation.cores = 4;
            virtualisation.qemu.options = lib.mkIf isCrossArch [
              "-machine q35,accel=tcg"
              "-cpu max"
            ];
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
