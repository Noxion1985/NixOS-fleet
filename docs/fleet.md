# Fleet-beheer

## Eén bron, één beheerroute

- **Colmena vanaf `nx-mgt01`:** centrale push via SSH naar een of meer hosts. Dit is de beoogde fleet-werkwijze.
- **Lokaal op de laptop:** `nixos-rebuild` gebruikt exact dezelfde flake-output voor herstel en testen.
- **Nieuwe laptop:** gebruik `scripts/provision-lab-client.sh`; doe geen handmatige LUKS- of `passwd`-stappen daarna.

Colmena is stateless. Er draait geen apart fleet-agent op de laptop. SSH-sleutels, een bereikbaar vast adres en het private credential-bestand zijn wel vereist.

## Vast adres in plaats van mDNS

De standaardwaarde in `flake.nix` is:

```nix
deployment.targetHost = "192.168.2.121";
```

Reserveer dit adres voor `lab-client` in DHCP; een DNS-record is optioneel. `services.avahi.enable` staat uit en de provisioning-wrapper accepteert geen `.local`-bootstrapadres. Als je een andere DNS-naam of IP gebruikt, wijzig dan zowel `flake.nix` als `TARGET_HOST` vóór de installatie.

Test de beheerroute vanaf `nx-mgt01`:

```bash
ssh root@192.168.2.121
```

Root-login is alleen met een geautoriseerde SSH-sleutel. Het lokale wachtwoord van `noxion` is voor Plasma en sudo, niet voor SSH.

## Credential-bestand bij activatie

`profiles/fleet-client.nix` gebruikt:

```nix
users.mutableUsers = false;
users.users.noxion.hashedPasswordFile = "/etc/fleet-secrets/noxion.hash";
```

De provisioning-wrapper plaatst dit bestand als root-only bestand op de laptop. Het bevat een hash, geen leesbaar wachtwoord, en staat niet in Git of de Nix-store. De activatie faalt gesloten als het bestand ontbreekt. Omdat `users.mutableUsers = false` staat, is `passwd` geen duurzame fleet-wijziging; roteer de hash via je private secret-proces. Bij een latere FreeIPA-koppeling kan deze lokale overgang worden vervangen door centrale identiteit.

## Builden en deployen

```bash
cd NixOS-fleet
git pull
nix develop
colmena build
colmena apply --on lab-client
```

Voor latere laptops met de tag `laptop`:

```bash
colmena apply --on @laptop
```

Deploy eerst naar één canary en pas daarna naar de rest van de fleet. Deze basisrepo deploy niet automatisch vanuit CI.

## Lokaal bijwerken

Vanuit een lokale clone op de laptop:

```bash
sudo nixos-rebuild switch --flake .#lab-client
```

Rechtstreeks vanuit GitHub:

```bash
sudo nixos-rebuild switch --flake github:Noxion1985/NixOS-fleet#lab-client
```

## Updates en rollback

1. Werk inputs bij met `nix flake update`.
2. Commit `flake.lock` en laat statische controles plus CI draaien.
3. Deploy naar `lab-client` als canary.
4. Controleer boot, TPM, login, SSH en applicaties voordat je verder uitrolt.

NixOS bewaart vorige generaties in systemd-boot. Start bij een slechte update een vorige generatie en herstel daarna de configuratie via Git.

## Volgende fleet-fasen

- sops-nix of een vergelijkbaar secret-mechanisme met per-host age-keys voor verdere geheimen.
- WireGuard en pas daarna centraler beheer over VPN.
- FreeIPA voor identiteit en Keycloak voor applicaties.
- Eigen binary cache en gestructureerde canary-groepen.
- PCR-binding/measured boot als afzonderlijk geteste hardening-stap, niet als ongecontroleerde wijziging tijdens een installatie.
