{ ... }:
{
  disko.devices.disk.main = {
    type = "disk";

    # BELANGRIJK: vervang deze placeholder voor installatie door de exacte
    # /dev/disk/by-id/-naam van de interne SSD. Controleer met lsblk en
    # ls -l /dev/disk/by-id/. Deze placeholder voorkomt per ongeluk wissen.
    device = "/dev/disk/by-id/WIJZIG-DIT-NA-LSBLK";

    content = {
      type = "gpt";
      partitions = {
        ESP = {
          name = "ESP";
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };

        luks = {
          name = "luks";
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            passwordFile = "/tmp/luks-password";
            settings.allowDiscards = false;

            content = {
              type = "btrfs";
              extraArgs = [ "-f" "-L" "nixos" ];
              subvolumes = {
                "/root" = {
                  mountpoint = "/";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/home" = {
                  mountpoint = "/home";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/nix" = {
                  mountpoint = "/nix";
                  mountOptions = [ "compress=zstd" "noatime" ];
                };
                "/swap" = {
                  mountpoint = "/.swapvol";
                  swap.swapfile.size = "8G";
                };
              };
            };
          };
        };
      };
    };
  };
}
