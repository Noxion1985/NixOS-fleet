#!/usr/bin/env bash
# Draait op de NixOS-installer, nadat nixos-anywhere de install-fase heeft
# afgerond en vóórdat de laptop opnieuw opstart. Geen geheimen worden geprint.
set -euo pipefail
set +x

export PATH="/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"

fail() {
  printf 'FINALIZE-FOUT: %s\n' "$*" >&2
  exit 1
}

LUKS_DEVICE="${1:?gebruik: finalize-install.sh LUKS_DEVICE INITIAL_KEY RECOVERY_KEY [TARGET_ROOT]}"
INITIAL_KEY="${2:?ontbreekt: INITIAL_KEY}"
RECOVERY_KEY="${3:?ontbreekt: RECOVERY_KEY}"
TARGET_ROOT="${4:-/mnt}"

for command in cryptsetup systemd-cryptenroll systemd-cryptsetup shred findmnt; do
  command -v "$command" >/dev/null 2>&1 || fail "commando ontbreekt op de installer: $command"
done

[[ -b "$LUKS_DEVICE" ]] || fail "LUKS-device bestaat niet: $LUKS_DEVICE"
[[ -s "$INITIAL_KEY" ]] || fail "tijdelijke initiële sleutel ontbreekt"
[[ -s "$RECOVERY_KEY" ]] || fail "tijdelijke recovery-sleutel ontbreekt"
[[ -d "$TARGET_ROOT/nix/store" ]] || fail "doelroot is niet gemount op $TARGET_ROOT"
findmnt -n "$TARGET_ROOT" >/dev/null || fail "geen mount gevonden op $TARGET_ROOT"

# Controleer de daadwerkelijk geïnstalleerde initrd-configuratie. Een
# /etc/crypttab op het doel is niet verplicht bij systemd-initrd.
mapfile -t crypttabs < <(find "$TARGET_ROOT/nix/store" -maxdepth 1 -type f -name '*-initrd-crypttab' -print)
(( ${#crypttabs[@]} > 0 )) || fail "geen initrd-crypttab gevonden in de doelclosure"

crypttab_found=0
for crypttab in "${crypttabs[@]}"; do
  if grep -qE '^cryptroot[[:space:]]' "$crypttab"; then
    crypttab_found=1
    printf 'Geïnstalleerde initrd-crypttab: %s\n' "$crypttab"
    cat "$crypttab"
    grep -Eq '^cryptroot[[:space:]]+[^[:space:]]+[[:space:]]+-[[:space:]]+([^[:space:]]*,)?tpm2-device=auto([,[:space:]]|$)' "$crypttab" \
      || fail "cryptroot heeft geen tpm2-device=auto met een lege key-file-veld"
    if grep -Eq '^cryptroot.*(/tmp/luks-password|/tmp/fleet-recovery.key)' "$crypttab"; then
      fail "een tijdelijke sleutel is permanent in de initrd-crypttab terechtgekomen"
    fi
  fi
done
(( crypttab_found == 1 )) || fail "geen cryptroot-regel gevonden in de initrd-crypttab"

if [[ -f "$TARGET_ROOT/etc/crypttab" ]]; then
  cat "$TARGET_ROOT/etc/crypttab"
  if grep -Eq '(/tmp/luks-password|/tmp/fleet-recovery.key)' "$TARGET_ROOT/etc/crypttab"; then
    fail "een tijdelijke sleutel staat in /etc/crypttab van het doel"
  fi
fi

# De private hash is de enige file die in deze map mag blijven staan.
[[ -s "$TARGET_ROOT/etc/fleet-secrets/noxion.hash" ]] || fail "noxion-hash ontbreekt in de doelroot"
[[ "$(stat -c '%a' "$TARGET_ROOT/etc/fleet-secrets")" == "700" ]] \
  || fail "fleet-secrets heeft niet modus 700"
[[ "$(stat -c '%a' "$TARGET_ROOT/etc/fleet-secrets/noxion.hash")" == "600" ]] \
  || fail "noxion.hash heeft niet modus 600"
unexpected_secret="$(find "$TARGET_ROOT/etc/fleet-secrets" -maxdepth 1 -type f ! -name 'noxion.hash' -print -quit)"
[[ -z "$unexpected_secret" ]] || fail "onverwachts extra geheim in /etc/fleet-secrets"

if ! compgen -G '/dev/tpmrm*' >/dev/null && [[ ! -e /dev/tpm0 ]]; then
  fail "geen TPM2-device zichtbaar op de installer"
fi

# Disko maakt bij deze verse layout de initiële sleutel in slot 0. Verifieer
# dat expliciet voordat we later alleen die slot mogen wissen.
cryptsetup open --test-passphrase --key-slot=0 --key-file="$INITIAL_KEY" "$LUKS_DEVICE" >/dev/null \
  || fail "de tijdelijke sleutel past niet op de verwachte initiële slot 0"

cleanup() {
  systemd-cryptsetup detach fleet-tpm-check >/dev/null 2>&1 || true
  systemd-cryptsetup detach fleet-recovery-check >/dev/null 2>&1 || true
  systemd-cryptsetup detach fleet-initial-check >/dev/null 2>&1 || true
}
trap cleanup EXIT

test_unlock() {
  local name="$1"
  shift
  systemd-cryptsetup detach "$name" >/dev/null 2>&1 || true
  systemd-cryptsetup attach "$name" "$LUKS_DEVICE" "$@"
  systemd-cryptsetup detach "$name"
}

# Recovery is een willekeurige, centraal bewaarde LUKS-passphrase in een
# aparte slot. De initiële Disko-slot blijft tot alle tests geslaagd zijn.
cryptsetup luksAddKey --key-file="$INITIAL_KEY" "$LUKS_DEVICE" "$RECOVERY_KEY"

# Bewust geen PCR-binding en geen PIN in deze eerste lab-versie.
systemd-cryptenroll "$LUKS_DEVICE" \
  --unlock-key-file="$INITIAL_KEY" \
  --tpm2-device=auto \
  --tpm2-pcrs= \
  --tpm2-with-pin=no

# Test zowel de nieuwe TPM-token als de recovery-slot via systemd-cryptsetup.
test_unlock fleet-tpm-check - tpm2-device=auto,headless
test_unlock fleet-recovery-check "$RECOVERY_KEY" headless

# Pas nu mag de tijdelijke Disko-slot verdwijnen. Het ontgrendelen gebeurt
# hierbij via TPM; als dat niet werkt, blijft de initiële slot behouden.
systemd-cryptenroll "$LUKS_DEVICE" --unlock-tpm2-device=auto --wipe-slot=0

# Bewijs dat de oude sleutel niet meer werkt en dat beide bedoelde routes nog
# steeds werken. Bij een fout wordt niet gereboot door de wrapper.
if systemd-cryptsetup attach fleet-initial-check "$LUKS_DEVICE" "$INITIAL_KEY" headless; then
  systemd-cryptsetup detach fleet-initial-check >/dev/null 2>&1 || true
  fail "de tijdelijke initiële sleutel werkt nog steeds"
fi
test_unlock fleet-tpm-check - tpm2-device=auto,headless
test_unlock fleet-recovery-check "$RECOVERY_KEY" headless

enrollments="$(systemd-cryptenroll "$LUKS_DEVICE" --list)"
printf '%s\n' "$enrollments"
grep -q 'tpm2' <<<"$enrollments" || fail "geen TPM2-enrollment zichtbaar na de slot-wipe"

# Alleen na alle controles mogen de tijdelijke kopieën op de installer weg.
shred -u "$INITIAL_KEY" "$RECOVERY_KEY"
printf 'FINALIZE-OK: TPM en recovery getest; tijdelijke LUKS-slot gewist.\n'
