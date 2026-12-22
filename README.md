# NixOS-fleet

Declaratieve NixOS-configuratie voor soevereine laptops die als fleet worden beheerd. GitHub is de bron van waarheid, Colmena push't wijzigingen vanaf `nx-mgt01` via SSH.

> Deze repository is publiek. Plaats nooit wachtwoorden, LUKS-passphrases, private SSH-keys, age-private-keys of andere geheimen in Git.

## Huidige scope

- NixOS 26.05 op `x86_64-linux`.
- Host `lab-client` voor de Dell Latitude 5400.
- KDE Plasma 6 met Plasma Login Manager.
- systemd-boot, LUKS en Btrfs via Disko.
- Gebruiker `noxion` met `zsh` en `wheel`-rechten.
- SSH uitsluitend met publieke sleutels; root-SSH voor Colmena met `prohibit-password`.
- Avahi voor de eerste verbinding via `lab-client.local`.
- Colmena-hive en een lokale `nixos-rebuild`-output vanuit dezelfde configuratie.
- GitHub Actions voor `nix flake check`.

VPN, FreeIPA, Keycloak, Nextcloud, sops-nix en applicaties zijn bewust nog geen onderdeel van deze basisfase.

## Structuur

- `flake.nix`: inputs, Colmena-hive, NixOS-output, devshell en CI-check.
- `hosts/lab-client/`: hostspecifieke schijf- en hardwareconfiguratie.
- `profiles/base.nix`: minimale basis voor een laptop.
- `profiles/fleet-client.nix`: gebruikers, SSH en fleet-toegang.
- `profiles/plasma.nix`: Plasma 6 en Plasma Login Manager.
- `docs/install.md`: installatie van de eerste laptop.
- `docs/fleet.md`: lokaal beheer en beheer met Colmena.

## Voor installatie verplicht

1. Vervang in `hosts/lab-client/disk.nix` de placeholder `WIJZIG-DIT-NA-LSBLK` door de exacte `/dev/disk/by-id/`-naam van de interne SSD.
2. Maak de LUKS-passphrase tijdens installatie als `/tmp/luks-password` op het doel systeem, niet in Git.
3. Stel na installatie een lokaal wachtwoord voor `noxion` in met `passwd noxion`.
4. Controleer of `lab-client.local` vanaf `nx-mgt01` resolveert. Wijzig anders `deployment.targetHost` in `flake.nix` naar het vaste IP-adres of de DNS-naam.

## Evalueren

```bash
nix flake lock
nix flake check
```

Zie [docs/install.md](docs/install.md) voor de eerste installatie en [docs/fleet.md](docs/fleet.md) voor daarna.
