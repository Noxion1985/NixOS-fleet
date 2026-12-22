{ pkgs, ... }:
let
  # Alleen publieke SSH-sleutels. Nooit private keys in deze repo plaatsen.
  authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMuqz6Yg+VzCBEP8QnoXvz9+vuKq9KJzIi0Q9m7kK3Tt"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEAkBwuIhNacDXZwgRnZhSzL8fsF8t0xnxUrCXYD/3Ed"
  ];
in
{
  services.openssh = {
    enable = true;
    settings = {
      # Het noxion-wachtwoord is voor Plasma en sudo, niet voor SSH.
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # Bootstrap gebruikt het expliciete adres in flake.nix, niet mDNS.
  services.avahi.enable = false;

  # Lokaal wachtwoordbeheer is declaratief. De hash wordt tijdens provisioning
  # als root-only bestand geïnjecteerd en staat niet in Git of de Nix-store.
  users.mutableUsers = false;
  users.users = {
    noxion = {
      isNormalUser = true;
      description = "Jelle Post";
      extraGroups = [ "wheel" "networkmanager" ];
      shell = pkgs.zsh;
      hashedPasswordFile = "/etc/fleet-secrets/noxion.hash";
      openssh.authorizedKeys.keys = authorizedKeys;
    };

    # Root heeft bewust geen lokaal wachtwoord: beheer via SSH-sleutel of
    # via sudo vanuit noxion. Zo blijft er geen tweede snowflake-wachtwoord.
    root.openssh.authorizedKeys.keys = authorizedKeys;
  };

  # Faalt gesloten als een host zonder de private provisioning-payload wordt
  # geactiveerd. De wrapper controleert dit bestand ook vóór de eerste boot.
  system.activationScripts.fleetCredentials = {
    deps = [ "users" ];
    text = ''
      if [[ ! -s /etc/fleet-secrets/noxion.hash ]]; then
        echo "Ontbreekt: /etc/fleet-secrets/noxion.hash; gebruik de provisioning-wrapper." >&2
        exit 1
      fi
      chmod 700 /etc/fleet-secrets
      chmod 600 /etc/fleet-secrets/noxion.hash
    '';
  };
}
