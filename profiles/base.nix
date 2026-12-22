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

  networking.networkmanager.enable = true;
  time.timeZone = "Europe/Amsterdam";

  # Wijzig dit naar "nl" als de laptop een NL-toetsenbord heeft.
  services.xserver.xkb.layout = "us";

  programs.zsh.enable = true;

  environment.systemPackages = with pkgs; [
    curl
    git
    vim
  ];
}
