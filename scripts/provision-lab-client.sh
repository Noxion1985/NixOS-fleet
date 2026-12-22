#!/usr/bin/env bash
# Reproduceerbare lab-client-installatie vanaf nx-mgt01.
# Lees docs/install.md eerst. Dit script wist de geselecteerde schijf.
set -euo pipefail
set +x
umask 077

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

fail() {
  printf 'PROVISION-FOUT: %s\n' "$*" >&2
  exit 1
}

INSTALLER_HOST="${INSTALLER_HOST:-root@192.168.2.121}"
TARGET_HOST="${TARGET_HOST:-${INSTALLER_HOST#*@}}"
DISK_DEVICE="${DISK_DEVICE:-/dev/disk/by-id/nvme-eui.0000000000000000707c184729050700}"
LUKS_DEVICE="${LUKS_DEVICE:-${DISK_DEVICE}-part2}"
FLAKE="${FLAKE:-${REPO_ROOT}#lab-client}"
SECRET_DIR="${SECRET_DIR:-${REPO_ROOT}/.fleet-secrets/lab-client}"
SSH_IDENTITY="${SSH_IDENTITY:-}"
[[ -n "$SSH_IDENTITY" ]] || fail "zet SSH_IDENTITY naar je privé-beheersleutel; zo voorkomen we een lockout na de reboot"
BUILD_ON="${BUILD_ON:-local}"
NIXOS_ANYWHERE_REF="${NIXOS_ANYWHERE_REF:-github:nix-community/nixos-anywhere/d4613c2d04de3d3e0208f8dc1fcbdd0b655b3d4a}"
KEXEC_URL="${KEXEC_URL:-https://github.com/nix-community/nixos-images/releases/download/nixos-26.05/nixos-kexec-installer-noninteractive-x86_64-linux.tar.gz}"

case "$INSTALLER_HOST" in
  *@*) INSTALLER_SSH="$INSTALLER_HOST" ;;
  *) INSTALLER_SSH="root@$INSTALLER_HOST" ;;
esac
case "$TARGET_HOST" in
  *@*) TARGET_SSH="$TARGET_HOST" ;;
  *) TARGET_SSH="root@$TARGET_HOST" ;;
esac
TARGET_ADDRESS="${TARGET_HOST#*@}"

SSH_OPTS=(
  -o BatchMode=yes
  -o ConnectTimeout=5
  -o StrictHostKeyChecking=no
  -o UserKnownHostsFile=/dev/null
)
if [[ -n "$SSH_IDENTITY" ]]; then
  SSH_OPTS+=(-i "$SSH_IDENTITY" -o IdentitiesOnly=yes)
fi

for command in nix ssh ssh-keygen openssl shred; do
  command -v "$command" >/dev/null 2>&1 || fail "commando ontbreekt op nx-mgt01: $command"
done
[[ -f "$REPO_ROOT/flake.nix" ]] || fail "geen flake.nix gevonden"
[[ -f "$SSH_IDENTITY" ]] || fail "SSH_IDENTITY bestaat niet: $SSH_IDENTITY"
if ! installer_public_key="$(ssh-keygen -y -f "$SSH_IDENTITY")"; then
  fail "kan de publieke sleutel niet uit SSH_IDENTITY lezen"
fi
grep -F "$installer_public_key" "$REPO_ROOT/profiles/fleet-client.nix" >/dev/null \
  || fail "de publieke sleutel van SSH_IDENTITY staat niet in authorizedKeys; voeg hem eerst toe"
unset installer_public_key
[[ "$DISK_DEVICE" =~ ^/dev/disk/by-id/[A-Za-z0-9._-]+$ ]] || fail "onveilig of onbekend DISK_DEVICE-formaat"
[[ "$LUKS_DEVICE" == "${DISK_DEVICE}-part2" ]] || fail "deze wrapper verwacht de LUKS-partitie direct na de schijf: ${DISK_DEVICE}-part2"
[[ "$TARGET_ADDRESS" != *'.local'* ]] || fail "gebruik een vast IP/DNS-adres, geen mDNS/.local"
[[ "$TARGET_ADDRESS" != -* && "$TARGET_ADDRESS" =~ ^[A-Za-z0-9_.:-]+$ ]] || fail "onveilig TARGET_HOST-formaat"
grep -F "device = \"$DISK_DEVICE\";" "$REPO_ROOT/hosts/lab-client/disk.nix" >/dev/null \
  || fail "DISK_DEVICE komt niet overeen met hosts/lab-client/disk.nix"
grep -F "targetHost = \"$TARGET_ADDRESS\";" "$REPO_ROOT/flake.nix" >/dev/null \
  || fail "TARGET_HOST komt niet overeen met deployment.targetHost in flake.nix"

printf 'Installer: %s; doel na reboot: %s\n' "$INSTALLER_SSH" "$TARGET_SSH"
printf 'Te wissen schijf: %s\n' "$DISK_DEVICE"
# Toon alleen apparaatinformatie; nooit sleutel- of wachtwoordinhoud.
ssh "${SSH_OPTS[@]}" "$INSTALLER_SSH" "test -b $DISK_DEVICE && lsblk -o NAME,SIZE,MODEL,TRAN && ls -l /dev/disk/by-id/"
installer_version="$(ssh "${SSH_OPTS[@]}" "$INSTALLER_SSH" '. /etc/os-release; printf "%s" "${VERSION_ID:-}"')"
printf 'Installer-versie: %s\n' "$installer_version"
case "$installer_version" in
  26.05*) ;;
  *) fail "gebruik een NixOS 26.05-installer; gevonden: ${installer_version:-onbekend}" ;;
esac

if [[ "${CHECK_ONLY:-0}" == "1" ]]; then
  printf 'CHECK-OK: installer en schijf zijn bereikbaar. Er is niets gewijzigd.\n'
  exit 0
fi

[[ "${YES_WIPE:-}" == "YES" ]] || fail "zet YES_WIPE=YES pas nadat je bovenstaand schijfoverzicht hebt gecontroleerd"

mkdir -p "$SECRET_DIR"
chmod 700 "$SECRET_DIR"

# Eenmalig een wachtwoord vragen; daarna wordt alleen de hash bewaard. Voor
# niet-interactieve uitrol kan een bestaande private hash in SECRET_DIR liggen.
if [[ ! -s "$SECRET_DIR/noxion.hash" ]]; then
  [[ -t 0 ]] || fail "noxion.hash ontbreekt en er is geen terminal om een wachtwoord te vragen"
  read -r -s -p 'Kies een lokaal wachtwoord voor noxion: ' noxion_password
  printf '\n'
  read -r -s -p 'Herhaal het wachtwoord voor noxion: ' noxion_password_check
  printf '\n'
  [[ -n "$noxion_password" ]] || fail "het noxion-wachtwoord mag niet leeg zijn"
  [[ "$noxion_password" == "$noxion_password_check" ]] || fail "de wachtwoorden zijn niet gelijk"
  noxion_hash="$(printf '%s' "$noxion_password" | openssl passwd -6 -stdin)"
  printf '%s\n' "$noxion_hash" > "$SECRET_DIR/noxion.hash"
  unset noxion_password noxion_password_check noxion_hash
fi
chmod 600 "$SECRET_DIR/noxion.hash"
grep -q '^\$6\$' "$SECRET_DIR/noxion.hash" || fail "noxion.hash is geen SHA-512-crypt-hash"
[[ "$(wc -l < "$SECRET_DIR/noxion.hash")" -eq 1 ]] || fail "noxion.hash moet exact één regel bevatten"

if [[ ! -s "$SECRET_DIR/recovery.key" ]]; then
  printf '%s' "$(openssl rand -hex 32)" > "$SECRET_DIR/recovery.key"
fi
chmod 600 "$SECRET_DIR/recovery.key"

# Deze sleutel is alleen voor Disko en wordt na geslaagde enrollment gewist.
INITIAL_KEY="$SECRET_DIR/.luks-initial.key"
printf '%s' "$(openssl rand -hex 32)" > "$INITIAL_KEY"
chmod 600 "$INITIAL_KEY"

PAYLOAD_DIR="$(mktemp -d)"
FINALIZED=0
cleanup() {
  rm -rf "$PAYLOAD_DIR"
  # Bij een mislukte finalisatie blijft de initiële sleutel bewust bewaard;
  # anders zou een halve installatie niet meer te herstellen zijn.
  if [[ "$FINALIZED" == "1" && -f "$INITIAL_KEY" ]]; then
    shred -u "$INITIAL_KEY" >/dev/null 2>&1 || rm -f "$INITIAL_KEY"
  fi
}
trap cleanup EXIT

mkdir -p "$PAYLOAD_DIR/etc/fleet-secrets"
cp "$SECRET_DIR/noxion.hash" "$PAYLOAD_DIR/etc/fleet-secrets/noxion.hash"
# Alleen de geheime submap wordt 700; /etc zelf moet 755 blijven na de tar-copy.
chmod 755 "$PAYLOAD_DIR/etc"
chmod 700 "$PAYLOAD_DIR/etc/fleet-secrets"
chmod 600 "$PAYLOAD_DIR/etc/fleet-secrets/noxion.hash"

ANYWHERE_IDENTITY_ARGS=()
if [[ -n "$SSH_IDENTITY" ]]; then
  ANYWHERE_IDENTITY_ARGS=(-i "$SSH_IDENTITY")
fi

printf 'Privébestanden staan in %s; deze map is geen deel van Git.\n' "$SECRET_DIR"
printf 'Start Disko en nixos-install zonder reboot.\n'
nix run "$NIXOS_ANYWHERE_REF" -- \
  "${ANYWHERE_IDENTITY_ARGS[@]}" \
  --kexec "$KEXEC_URL" \
  --flake "$FLAKE" \
  --target-host "$INSTALLER_SSH" \
  --ssh-option BatchMode=yes \
  --generate-hardware-config nixos-generate-config "$REPO_ROOT/hosts/lab-client/hardware-configuration.nix" \
  --extra-files "$PAYLOAD_DIR" \
  --disk-encryption-keys /tmp/luks-password "$INITIAL_KEY" \
  --disk-encryption-keys /tmp/fleet-recovery.key "$SECRET_DIR/recovery.key" \
  --phases kexec,disko,install \
  --build-on "$BUILD_ON"

printf 'Installatie staat klaar; controleer initrd en enroll TPM/recovery.\n'
ssh "${SSH_OPTS[@]}" "$INSTALLER_SSH" 'bash -s' -- \
  "$LUKS_DEVICE" /tmp/luks-password /tmp/fleet-recovery.key /mnt \
  < "$REPO_ROOT/scripts/finalize-install.sh"
FINALIZED=1

# Unmounten is een aparte verplichte stap. Als dit faalt, wordt niet gereboot.
ssh "${SSH_OPTS[@]}" "$INSTALLER_SSH" 'set -e; swapoff -a || true; umount -R /mnt'
ssh "${SSH_OPTS[@]}" "$INSTALLER_SSH" 'nohup sh -c "sleep 3 && reboot" >/dev/null 2>&1 &' >/dev/null 2>&1 || true

printf 'Wachten op het vaste doeladres %s (geen mDNS).\n' "$TARGET_ADDRESS"
ready=0
for ((attempt=1; attempt<=60; attempt++)); do
  if ssh "${SSH_OPTS[@]}" "$TARGET_SSH" '[[ "$(hostname)" == "lab-client" && -s /etc/fleet-secrets/noxion.hash ]]' >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 5
done
[[ "$ready" == "1" ]] || fail "doel niet bereikbaar via $TARGET_ADDRESS; controleer de DHCP-reservering (DNS is optioneel) en de laptopconsole"

ssh "${SSH_OPTS[@]}" "$TARGET_SSH" 'bash -s' -- "$LUKS_DEVICE" \
  < "$REPO_ROOT/scripts/verify-installed.sh"

printf 'PROVISION-OK: lab-client is geïnstalleerd en de eerste boot is gecontroleerd.\n'
printf 'Recovery en de noxion-hash blijven privé in %s.\n' "$SECRET_DIR"
