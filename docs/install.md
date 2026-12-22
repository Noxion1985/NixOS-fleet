# lab-client installeren

Deze procedure installeert NixOS vanaf `nx-mgt01` met een gepinde `nixos-anywhere` en Disko. **De geselecteerde schijf wordt volledig gewist.** Ga alleen verder als alle gegevens op de Latitude 5400 weg mogen.

Het doel is deploy-and-go: na een geslaagde run zijn LUKS/TPM, de lokale `noxion`-login, SSH en het vaste netwerkadres al ingericht. Er is geen `passwd noxion` of handmatige TPM-enrollment meer na de installatie.

## 1. Voorwaarden op nx-mgt01

- Nix met flakes, Git, OpenSSH en OpenSSL zijn beschikbaar.
- Je hebt deze repository uitgepakt en staat in de repository-root.
- `SSH_IDENTITY` is verplicht en verwijst naar je private beheersleutel, bijvoorbeeld `SSH_IDENTITY="$HOME/.ssh/id_ed25519"`. Die sleutel moet geautoriseerd zijn voor root op de **installer**. De bijbehorende **publieke** sleutel moet ook al in `authorizedKeys` in `profiles/fleet-client.nix` staan, anders kom je na de reboot niet bij root-SSH. De wrapper weigert te starten als die publieke sleutel ontbreekt.
- `192.168.2.121` is een vast adres voor `lab-client` via een DHCP-reservering; een DNS-record is optioneel. Dit adres staat ook in `flake.nix`; mDNS is niet nodig.
- Controleer de exacte interne SSD met `lsblk` en `/dev/disk/by-id/`. De standaardwaarde in `disk.nix` is de bekende ADATA LEGEND 900 van dit lab.

Voer desgewenst eerst de Nix-controles uit:

```bash
./scripts/static-check.sh
nix flake check
```

## 2. Laptop vanaf de NixOS 26.05 ISO starten

1. Start de laptop vanaf een NixOS 26.05 minimal ISO. De wrapper pint ook de kexecimage op de NixOS 26.05-release en weigert een andere installer-versie, zodat enrollment niet stilletjes met een andere userlandversie gebeurt.
2. Gebruik voor deze eerste run bij voorkeur Ethernet. Wifi en firmware zijn hardwarespecifiek; review de gegenereerde hardwareconfiguratie voordat je wifi als permanente beheerroute vertrouwt.
3. Zorg dat SSH op de installer draait en noteer het tijdelijke installer-IP:

```bash
# Dit wachtwoord geldt alleen voor de tijdelijke installer, niet voor het doel.
passwd
systemctl start sshd
ip -br -4 addr
```

4. Autoriseer vanaf `nx-mgt01` je publieke SSH-sleutel voor de installer, bijvoorbeeld:

```bash
ssh-copy-id -i "$HOME/.ssh/id_ed25519.pub" root@192.168.2.121
```

Gebruik het werkelijke installer-IP als dat afwijkt. De wrapper gebruikt daarna key-based SSH en valt niet terug op een wachtwoordprompt.

## 3. Alleen controleren, nog niets wissen

Voer op `nx-mgt01` uit:

```bash
CHECK_ONLY=1 \
INSTALLER_HOST=root@192.168.2.121 \
TARGET_HOST=192.168.2.121 \
SSH_IDENTITY="$HOME/.ssh/id_ed25519" \
  ./scripts/provision-lab-client.sh
```

Controleer de getoonde `lsblk`- en `by-id`-output. Als je een ander doeladres gebruikt, wijzig dan **ook** `deployment.targetHost` in `flake.nix`; de wrapper weigert bewust een mismatch. `CHECK_ONLY=1` wijzigt niets.

## 4. Installeren en automatisch afronden

```bash
YES_WIPE=YES \
INSTALLER_HOST=root@192.168.2.121 \
TARGET_HOST=192.168.2.121 \
SSH_IDENTITY="$HOME/.ssh/id_ed25519" \
  ./scripts/provision-lab-client.sh
```

Bij de eerste run vraagt het script twee keer een lokaal wachtwoord voor `noxion`. Het bewaart alleen een SHA-512-crypt-hash in de privémap. Daarna gebeuren deze stappen automatisch:

1. Disko partitionneert en versleutelt de schijf met een tijdelijke random sleutel.
2. `nixos-install` installeert de flake; de private hash wordt als root-only `/etc/fleet-secrets/noxion.hash` meegegeven.
3. De wrapper stopt vóór de reboot en controleert de geïnstalleerde initrd-crypttab op `tpm2-device=auto` en op afwezigheid van een permanente tijdelijke keyfile.
4. Het script enrollt een random recovery key en TPM2 zonder PCR-binding en zonder PIN.
5. Het test TPM en recovery via `systemd-cryptsetup`, wist pas daarna de tijdelijke Disko-slot en test beide routes opnieuw.
6. Pas na geslaagde controles worden de tijdelijke sleutels op de installer gewist, de mounts losgekoppeld en de laptop gereboot.
7. De wrapper controleert via het vaste IP de hostname, SSH, Plasma Login Manager, `noxion` en nog eenmaal TPM.

De gegenereerde `hosts/lab-client/hardware-configuration.nix` wordt door `nixos-anywhere` op de echte hardware gezet. Review dit bestand daarna zelf met `git diff` voordat je het commit en pusht.

## 5. Private bestanden en login

De standaardmap is `.fleet-secrets/lab-client/` op `nx-mgt01`:

- `noxion.hash`: alleen de hash van het lokale wachtwoord, modus `600`.
- `recovery.key`: de random LUKS-recovery key, modus `600`.
- `.luks-initial.key`: alleen tijdelijk tijdens de installatie; bij een mislukte finalisatie blijft deze bewust bewaard voor herstel.

De map heeft modus `700` en staat in `.gitignore`. De payload zet alleen de submap `fleet-secrets` op `700`; `/etc` blijft `755`. Maak een beveiligde back-up van de recovery key volgens je eigen secret-managementproces. Deel deze bestanden niet in Git, chat of Knowledge.

Na een geslaagde run:

- Log via Plasma Login Manager lokaal in als `noxion` met het door jou gekozen wachtwoord. Dit wachtwoord werkt ook voor `sudo`.
- Root heeft bewust **geen lokaal wachtwoord**. Beheer gaat via `ssh root@192.168.2.121` met je private SSH-sleutel, of via `sudo` vanuit `noxion`.
- SSH-wachtwoordlogin is uitgeschakeld; het `noxion`-wachtwoord is dus niet bedoeld voor SSH.
- `users.mutableUsers = false` maakt wachtwoordbeheer declaratief. Gebruik `passwd` niet als duurzame fleet-wijziging; roteer de privé-hash via je secret-proces en de volgende provisioning/deploy.
- Er is geen `.local`-naam nodig voor Colmena.

## 6. Als iets stopt

**Reboot niet zelf als de wrapper een fout vóór de reboot meldt.** De installer en de tijdelijke herstelroute moeten intact blijven. Lees de foutmelding en los de configuratie op.

- Vóór het wissen van de initiële slot zijn de tijdelijke sleutel en de installer nog beschikbaar.
- Na het wissen van de initiële slot zijn TPM en de centrale recovery key de bedoelde routes. De recovery key blijft privé op `nx-mgt01`.
- Bij een TPM-bootfout kun je op de LUKS-prompt de recovery key gebruiken. Als de laptop niet meer bereikbaar is, is een nieuwe installatie met deze wrapper de herstelroute.
- Een mislukte post-bootcontrole betekent niet dat je opnieuw een wachtwoord met de hand moet instellen; herstel eerst de declaratieve configuratie of gebruik recovery.

## 7. Daarna beheren

```bash
nix develop
colmena build
colmena apply --on lab-client
```

Zie [fleet.md](fleet.md) voor updates, rollback en de volgende fleet-fasen.
