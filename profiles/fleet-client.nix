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
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # Maakt lab-client.local beschikbaar voor de eerste Colmena-verbinding.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    publish = {
      enable = true;
      addresses = true;
    };
  };

  users.users = {
    noxion = {
      isNormalUser = true;
      description = "Jelle Post";
      extraGroups = [ "wheel" "networkmanager" ];
      shell = pkgs.zsh;
      openssh.authorizedKeys.keys = authorizedKeys;
    };

    # Colmena push't als root via SSH. Alleen sleutels, geen wachtwoordlogin.
    root.openssh.authorizedKeys.keys = authorizedKeys;
  };
}
