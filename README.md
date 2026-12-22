# NixOS-fleet

Declaratieve NixOS-configuratie voor soevereine laptops die als fleet worden beheerd. GitHub is de bron van waarheid; Colmena pusht wijzigingen vanaf `nx-mgt01` via SSH.

> Deze repository is publiek. Plaats nooit wachtwoorden, LUKS-sleutels, recovery keys, private SSH-keys, age-private-keys of andere geheimen in Git, chat of Knowledge.

## Huidige scope

- NixOS 26.05 op `x86_64-linux`.
- Host `lab-client` voor de Dell Latitude 5400.
- KDE Plasma 6 met Plasma Login Manager en een expliciete exclusions-lijst.
- systemd-boot, LUKS en Btrfs via Disko, zonder Btrfs-compressie.
- TPM2-ontgrendeling zonder PCR-binding of PIN, plus een centraal bewaarde recovery key.
- Gebruiker `noxion` met `zsh`, `wheel`-rechten en een privé geïnjecteerde wachtwoordhash.
- SSH uitsluitend met publieke sleutels; root-SSH voor Colmena met `prohibit-password`.
- Vast beheeradres `192.168.2.121`; geen afhankelijkheid van `lab-client.local`/mDNS.
- Colmena-hive, een lokale `nixos-rebuild`-output en GitHub Actions voor statische controles en `nix flake check`.

VPN, FreeIPA, Keycloak, Nextcloud, sops-nix en applicaties zijn bewust nog geen onderdeel van deze basisfase. De lokale `noxion`-hash is een overgang naar FreeIPA, geen permanent gewenste identiteitsarchitectuur.

## Structuur

- `flake.nix`: inputs, Colmena-hive, NixOS-output, devshell en CI-check.
- `hosts/lab-client/`: hostspecifieke schijf- en hardwareconfiguratie.
- `profiles/base.nix`: minimale basis voor een laptop.
- `profiles/fleet-client.nix`: gebruikers, SSH, credential-file en fleet-toegang.
- `profiles/plasma.nix`: Plasma 6, Plasma Login Manager en minimale package-/servicekeuzes.
- `scripts/provision-lab-client.sh`: één wrapperscript voor installatie, enrollment, controle en eerste boot.
- `scripts/finalize-install.sh`: veiligheidscontroles en LUKS-enrollment op de installer.
- `scripts/verify-installed.sh`: controles op de herstartte laptop.
- `docs/install.md`: volledige installatie- en herstelprocedure.
- `docs/fleet.md`: beheer met Colmena.
- `docs/design-decisions.md`: ontwerpkeuzes en acceptatiecriteria.

## Installatie in het kort

Lees eerst [docs/install.md](docs/install.md). Zorg dat de publieke tegenhanger van `SSH_IDENTITY` al in `profiles/fleet-client.nix` staat en dat `192.168.2.121` via DHCP is gereserveerd (een DNS-record is optioneel). De korte vorm op `nx-mgt01` is:

```bash
# Controleer eerst de installer, het vaste doeladres en de schijf.
CHECK_ONLY=1 INSTALLER_HOST=root@192.168.2.121 TARGET_HOST=192.168.2.121 \
  SSH_IDENTITY="$HOME/.ssh/id_ed25519" ./scripts/provision-lab-client.sh

# Pas na controle van de lsblk-output: dit wist de geselecteerde schijf.
YES_WIPE=YES INSTALLER_HOST=root@192.168.2.121 TARGET_HOST=192.168.2.121 \
  SSH_IDENTITY="$HOME/.ssh/id_ed25519" ./scripts/provision-lab-client.sh
```

De wrapper vraagt bij de eerste run een wachtwoord voor `noxion`, maakt een random recovery key en voert de installatie uit zonder handmatige `passwd`-, LUKS- of TPM-stappen daarna. Private bestanden komen in `.fleet-secrets/lab-client/` en worden door `.gitignore` uitgesloten.

## Evalueren

```bash
./scripts/static-check.sh
nix flake lock
nix flake check
```

De ZIP is een code-snapshot, geen bewijs dat een Nix-build of fysieke boot al is uitgevoerd. Laat CI groen worden en test eerst één canary voordat je verder uitrolt.
