# jetlink: Jetson Orin Nano Super on Ubuntu (Jetson Linux 39), managed by system-manager, not NixOS.
# Build on the Jetson's own store and activate there: `make jetlink-switch`.
{ inputs, ... }:
{
  flake.systemConfigs.jetlink = inputs.system-manager.lib.makeSystemConfig {
    modules = [ ./_system.nix ];
    specialArgs = { inherit inputs; };
  };
}
