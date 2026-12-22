# lab-client installeren

Deze procedure installeert NixOS vanaf `nx-mgt01` met `nixos-anywhere` en Disko. **De geselecteerde schijf wordt volledig gewist.** Ga alleen verder als alle gegevens op de Latitude 5400 weg mogen.

## 1. Laptop vanaf de NixOS 26.05 ISO starten

1. Start de laptop vanaf een NixOS 26.05 minimal ISO.
2. Sluit bij voorkeur Ethernet aan. Configureer anders wifi vanaf de installerconsole.
3. Zet een tijdelijk root-wachtwoord voor de installersessie:

```bash
passwd
systemctl start sshd
ip -br -4 addr
```

4. Noteer het IP-adres van de laptop.

## 2. LUKS-passphrase buiten Git klaarzetten

Voer dit uit op de laptop in de installerconsole. De passphrase wordt niet in de repo opgeslagen. `printf` zonder newline is belangrijk.

```bash
read -s -p "LUKS-passphrase: " LUKS_PASSWORD; echo
printf '%s' "$LUKS_PASSWORD" > /tmp/luks-password
chmod 600 /tmp/luks-password
unset LUKS_PASSWORD
```

## 3. Repository en schijf controleren

Voer op `nx-mgt01` uit:

```bash
git clone https://github.com/Noxion1985/NixOS-fleet.git
cd NixOS-fleet
```

Controleer vanaf `nx-mgt01` welke schijf de interne SSD is:

```bash
ssh root@<IP-VAN-DE-LAPTOP> 'lsblk -o NAME,SIZE,MODEL,TRAN'
ssh root@<IP-VAN-DE-LAPTOP> 'ls -l /dev/disk/by-id/'
```

Wijzig in `hosts/lab-client/disk.nix` alleen deze regel:

```nix
device = "/dev/disk/by-id/WIJZIG-DIT-NA-LSBLK";
```

in bijvoorbeeld:

```nix
device = "/dev/disk/by-id/Exacte-naam-van-de-interne-SSD";
```

Controleer het model en de capaciteit tweemaal. Een verkeerde `by-id`-naam wist de verkeerde schijf. Commit en push deze hostspecifieke wijziging voordat je verdergaat.

## 4. Inputs vastleggen

```bash
nix flake lock
git add flake.lock hosts/lab-client/disk.nix
git commit -m "Leg inputs en schijf van lab-client vast"
git push
```

Als de schijfwijziging al apart is gecommit, bevat deze commit alleen `flake.lock`.

## 5. Installatie starten

Zet het juiste IP-adres in de variabele en voer op `nx-mgt01` uit:

```bash
LAPTOP_IP="<IP-VAN-DE-LAPTOP>"

nix run github:nix-community/nixos-anywhere -- \
  --flake .#lab-client \
  --generate-hardware-config nixos-generate-config ./hosts/lab-client/hardware-configuration.nix \
  --target-host root@$LAPTOP_IP
```

Dit partitionneert en versleutelt de geselecteerde schijf en installeert de flake. `nixos-anywhere` vervangt ook de generieke `hardware-configuration.nix` door de gedetecteerde hardwareconfiguratie.

## 6. Gegenereerde hardware vastleggen

```bash
git add hosts/lab-client/hardware-configuration.nix flake.lock
git commit -m "Leg hardware van lab-client vast"
git push
nix flake check
```

## 7. Lokaal wachtwoord en eerste login

Maak via de root-SSH-sleutel een wachtwoord voor de dagelijkse gebruiker. Dit wachtwoord komt niet in Git.

```bash
ssh root@$LAPTOP_IP
passwd noxion
reboot
```

Bij een herinstallatie kan de SSH-hostkey zijn veranderd. Verwijder alleen de oude known-hostsregel nadat je zeker weet dat je met de juiste laptop verbindt:

```bash
ssh-keygen -R "$LAPTOP_IP"
```

Na de herstart ontgrendel je `cryptroot` met de LUKS-passphrase en log je via Plasma Login Manager in als `noxion`.
