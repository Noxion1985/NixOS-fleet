#!/usr/bin/env bash
# Draait op de herstartte doel-laptop via root-SSH. Geen geheimen worden geprint.
set -euo pipefail
set +x

export PATH="/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"

fail() {
  printf 'VERIFY-FOUT: %s\n' "$*" >&2
  exit 1
}

LUKS_DEVICE="${1:?gebruik: verify-installed.sh LUKS_DEVICE}"
[[ "$(hostname)" == "lab-client" ]] || fail "onverwachte hostname: $(hostname)"
[[ -b "$LUKS_DEVICE" ]] || fail "LUKS-device bestaat niet: $LUKS_DEVICE"
[[ -s /etc/fleet-secrets/noxion.hash ]] || fail "noxion-hash ontbreekt"
[[ "$(stat -c '%a' /etc/fleet-secrets/noxion.hash)" == "600" ]] || fail "noxion.hash heeft niet modus 600"
[[ ! -e /tmp/luks-password ]] || fail "tijdelijke LUKS-sleutel staat nog op het doel"
[[ ! -e /tmp/fleet-recovery.key ]] || fail "tijdelijke recovery-sleutel staat nog op het doel"

getent passwd noxion >/dev/null || fail "gebruiker noxion ontbreekt"
[[ "$(passwd -S noxion | awk '{print $2}')" == "P" ]] || fail "noxion heeft geen bruikbare wachtwoordhash"
systemctl is-active --quiet sshd || fail "sshd is niet actief"
systemctl is-active --quiet display-manager.service || fail "Plasma Login Manager is niet actief"
cryptsetup status cryptroot >/dev/null || fail "cryptroot is niet actief"

# Nogmaals een expliciete TPM-ontgrendeling testen op het draaiende doel.
systemd-cryptsetup detach fleet-postboot-tpm >/dev/null 2>&1 || true
trap 'systemd-cryptsetup detach fleet-postboot-tpm >/dev/null 2>&1 || true' EXIT
systemd-cryptsetup attach fleet-postboot-tpm "$LUKS_DEVICE" - tpm2-device=auto,headless
systemd-cryptsetup detach fleet-postboot-tpm
trap - EXIT

printf 'VERIFY-OK: hostname, SSH, Plasma, noxion en TPM zijn in orde.\n'
