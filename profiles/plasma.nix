{ pkgs, lib, ... }:
{
  services.desktopManager.plasma6 = {
    enable = true;
    enableQt5Integration = false;
  };
  services.displayManager.plasma-login-manager.enable = true;

  services.libinput.enable = true;

  # Behoud de ondersteunde NixOS-module. excludePackages filtert de
  # optionalPackages; de requiredPackages van Plasma blijven bewust intact.
  # Konsole en Dolphin blijven beschikbaar voor basisgebruik.
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    ark
    elisa
    gwenview
    okular
    kate
    ktexteditor
    khelpcenter
    spectacle
    ffmpegthumbs
    krdp
    plasma-browser-integration
    plasma-keyboard
    qtvirtualkeyboard
    baloo-widgets
    dolphin-plugins
  ];

  # Voorkom dat browserintegratie via een andere module toch wordt meegenomen.
  programs.firefox.nativeMessagingHosts.packages = lib.mkForce [ ];
  programs.chromium.enablePlasmaBrowserIntegration = lib.mkForce false;

  # Alleen diensten uitschakelen die voor deze lab-werkplek niet nodig zijn.
  programs.kde-pim.enable = false;
  services.geoclue2.enable = false;
  services.fwupd.enable = false;
  services.orca.enable = false;

  # PipeWire, powermanagement, udisks2 en NetworkManager blijven aan: dit zijn
  # bruikbare laptopfuncties, geen willekeurige closure-optimalisatie.
}
