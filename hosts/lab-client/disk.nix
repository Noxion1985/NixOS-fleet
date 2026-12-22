{ ... }:
{
  disko.devices.disk.main = {
    type = "disk";

    # Controleer deze by-id tegen lsblk voordat je de provisioning start.
    device = "/dev/disk/by-id/nvme-eui.0000000000000000707c184729050700";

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

            # Alleen een tijdelijke input voor Disko. De provisioning-wrapper
            # enrollt daarna TPM en recovery en wist deze initiële slot.
            passwordFile = "/tmp/luks-password";
            settings = {
              allowDiscards = false;
              # Deze optie wordt door Disko naar de initrd-crypttab gepropageerd.
              # Er is bewust geen settings.keyFile voor de tijdelijke sleutel.
              crypttabExtraOpts = [ "tpm2-device=auto" ];
            };

            content = {
              type = "btrfs";
              extraArgs = [ "-f" "-L" "nixos" ];
              subvolumes = {
                "/root" = {
                  mountpoint = "/";
                  mountOptions = [ "noatime" ];
                };
                "/home" = {
                  mountpoint = "/home";
                  mountOptions = [ "noatime" ];
                };
                "/nix" = {
                  mountpoint = "/nix";
                  mountOptions = [ "noatime" ];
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
