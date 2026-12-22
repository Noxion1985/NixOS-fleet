# Ontwerpkeuzes voor lab-client

## Deploy-and-go is de acceptatietest

Een laptop is pas klaar als één reproduceerbare workflow vanaf `nx-mgt01` de installatie, schijfversleuteling, TPM-enrollment, recovery, lokale gebruiker, SSH en netwerktoegang heeft afgerond. Handmatige `passwd`-, LUKS- of TPM-stappen na installatie zijn een bug in de workflow, niet een documentatie-detail.

De wrapper gebruikt de fasen `kexec,disko,install` van de gepinde `nixos-anywhere` en een expliciete NixOS 26.05-kexecimage; de rebootfase is bewust uitgeschakeld. Een aparte finalisatiefase controleert de geïnstalleerde initrd en pas daarna volgt een gecontroleerde reboot en post-bootverificatie.

## TPM en recovery

- Normale boot: TPM2 met `tpm2-device=auto`, zonder PCR-binding en zonder PIN.
- Herstel: een aparte random LUKS-passphrase in een eigen slot, privé bewaard op `nx-mgt01`.
- De tijdelijke Disko-sleutel is geen permanente boot-keyfile en wordt pas gewist nadat TPM en recovery getest zijn.
- PCR-binding en measured boot zijn een latere, afzonderlijk te testen hardening-stap. Zonder PCR-binding biedt TPM vooral gemak en bescherming van de sleutel in de TPM, niet het volledige ANSSI-measured-bootmodel.

De Franse publieke referentie is niet simpelweg “de overheid rolt TPM-only uit”. DINUM’s publieke SécurixOS/Bureautix-werk is een alpha NixOS-bouwkit; de bekeken Sécurix-code gebruikt FIDO2 en recovery voor LUKS en TPM-backed SSH-sleutels, niet een bewezen zero-touch TPM-only diskunlock. ANSSI-PA-054 adviseert full-disk encryption, fysieke sleutelbescherming zoals TPM, measured boot/PCRs en een pre-boot wachtwoord. Deze lab-keuze is daarom een bewuste convenience-keuze met recovery, geen bewering dat hij gelijk is aan het ANSSI-profiel.

Bronnen:
- [Sécurix LUKS-layout](https://github.com/cloud-gouv/securix/blob/69486f365fda5da5de9b7f17c166d7f06f26d1f5/modules/filesystems/securix_v2.nix)
- [Sécurix installer-bibliotheek](https://github.com/cloud-gouv/securix/blob/69486f365fda5da5de9b7f17c166d7f06f26d1f5/lib/default.nix)
- [ANSSI-PA-054](https://messervices.cyber.gouv.fr/documents-guides/guide_nomadisme_anssi_pa_054_v2.pdf)
- [systemd-cryptenroll](https://www.freedesktop.org/software/systemd/man/258/systemd-cryptenroll.html)

## Minimale Plasma, zonder een onondersteunde core-module

De ondersteunde NixOS Plasma-module blijft de basis. Qt5-integratie, KDE-PIM, Geoclue, FWUPD, Orca en een curated set optionele applicaties zijn uitgeschakeld. Konsole, Dolphin, PipeWire, powermanagement, udisks2 en NetworkManager blijven voor basisgebruik.

`environment.plasma6.excludePackages` filtert alleen `optionalPackages`. De omvangrijke `requiredPackages`-lijst blijft bestaan; er is in de gepinde module geen ondersteunde `coreOnly`-schakelaar. Een custom core-only Plasma-module is daarom een latere optimalisatie, geen vermomde wijziging in deze snapshot. Meet de closure na `nix flake check` voordat je verder schrapt.

Bron: [gepinde NixOS Plasma-module](https://github.com/NixOS/nixpkgs/blob/9412c2842aee838d1bcee360844529da829c1c21/nixos/modules/services/desktop-managers/plasma6.nix).

## Netwerk en identiteit

- Colmena en de wrapper gebruiken `192.168.2.121`, met een DHCP-/DNS-reservering als infrastructuurvoorwaarde.
- Avahi/mDNS is uitgeschakeld en is geen herstelroute.
- `noxion` krijgt een privé geïnjecteerde hash via een root-only bestand; er komt geen leesbaar wachtwoord in Git of de Nix-store. Met `users.mutableUsers = false` worden lokale `passwd`-wijzigingen niet declaratief beheerd.
- Root heeft geen lokaal wachtwoord. Root-SSH met een sleutel en sudo vanuit `noxion` zijn de declaratieve beheerroutes.
- FreeIPA blijft de beoogde latere identiteitsbron.

## Acceptatie na elke wijziging

1. `./scripts/static-check.sh` is groen.
2. `nix flake check` en CI zijn groen.
3. Een canary installeert zonder handmatige post-install-stappen.
4. De eerste boot ontgrendelt via TPM zonder prompt; recovery is afzonderlijk getest.
5. `noxion` kan lokaal inloggen en sudo gebruiken; root-SSH werkt met de beheersleutel.
6. Het vaste IP is bereikbaar zonder `.local`.
7. De Plasma-closure en draaiende diensten zijn gecontroleerd voordat verdere pakketten worden verwijderd.
