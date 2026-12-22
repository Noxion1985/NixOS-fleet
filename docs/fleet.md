# Fleet-beheer

## Twee manieren, één bron

- **Colmena vanaf `nx-mgt01`:** centrale push via SSH naar een of meer hosts. Dit is de beoogde fleet-werkwijze.
- **Lokaal op de laptop:** `nixos-rebuild` gebruikt exact dezelfde flake-output. Dit is nuttig voor herstel en testen.

Colmena is stateless. Er draait geen apart fleet-agent op de laptop. SSH-sleutels en netwerkbereikbaarheid zijn wel vereist.

## Eerste Colmena-verbinding

De standaardwaarde in `flake.nix` is:

```nix
deployment.targetHost = "lab-client.local";
```

Test naamresolutie en SSH vanaf `nx-mgt01`:

```bash
ping lab-client.local
ssh root@lab-client.local
```

Als mDNS niet werkt tussen de labnetwerken, wijzig dan alleen `targetHost` naar het vaste IP-adres of de DNS-naam van de laptop. Gebruik bij voorkeur een stabiele DNS-naam of DHCP-reservering.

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
2. Commit `flake.lock` en laat CI draaien.
3. Deploy naar `lab-client` als canary.
4. Controleer boot, login, SSH en applicaties voordat je verder uitrolt.

NixOS bewaart vorige generaties in systemd-boot. Start bij een slechte update een vorige generatie en herstel daarna de configuratie via Git.

## Volgende fleet-fasen

- sops-nix met per-host age-keys voor geheimen.
- WireGuard en pas daarna centraler beheer over VPN.
- FreeIPA voor identiteit en Keycloak voor applicaties.
- Eigen binary cache en gestructureerde canary-groepen.
