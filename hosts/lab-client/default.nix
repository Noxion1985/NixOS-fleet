{ ... }:
{
  imports = [
    ./disk.nix
    ./hardware-configuration.nix
    ../../profiles/base.nix
    ../../profiles/fleet-client.nix
    ../../profiles/plasma.nix
  ];

  networking.hostName = "lab-client";
  system.stateVersion = "26.05";
}
