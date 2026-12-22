{ pkgs, ... }:
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  boot.loader = {
    systemd-boot.enable = true;
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  # De initrd krijgt TPM2-ondersteuning. Enrollment vindt niet tijdens de
  # Nix-evaluatie plaats, maar door scripts/provision-lab-client.sh vóór de eerste boot.
  boot.initrd.systemd = {
    enable = true;
    tpm2.enable = true;
  };

  networking.networkmanager.enable = true;
  networking.firewall.allowedTCPPorts = [ 22 ];
  time.timeZone = "Europe/Amsterdam";

  # Wijzig dit naar "nl" als de laptop een NL-toetsenbord heeft.
  services.xserver.xkb.layout = "us";

  programs.zsh.enable = true;

  # De laptop wordt centraal beheerd; een lokale Git-client is niet nodig.
  environment.systemPackages = with pkgs; [
    curl
    vim
  ];
}
