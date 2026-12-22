#!/usr/bin/env bash
# Statische controles die geen Nix-, netwerk- of laptoptoegang vereisen.
set -euo pipefail

cd "$(dirname -- "${BASH_SOURCE[0]}")/.."

for script in scripts/*.sh; do
  bash -n "$script"
done

grep -Fq 'crypttabExtraOpts = [ "tpm2-device=auto" ];' hosts/lab-client/disk.nix
grep -Fq 'hashedPasswordFile = "/etc/fleet-secrets/noxion.hash";' profiles/fleet-client.nix
grep -Fq 'enableQt5Integration = false;' profiles/plasma.nix
grep -Fq 'targetHost = "192.168.2.121";' flake.nix
grep -Fq 'releases/download/nixos-26.05/nixos-kexec-installer-noninteractive-x86_64-linux.tar.gz' scripts/provision-lab-client.sh
grep -Fq 'chmod 755 "$PAYLOAD_DIR/etc"' scripts/provision-lab-client.sh

if grep -R -n -E --exclude-dir=.git --exclude='*.zip' \
  -e '-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY-----' .; then
  echo 'STATIC-FOUT: een private key lijkt in de repository te staan.' >&2
  exit 1
fi

if find . -path './.fleet-secrets/*' -type f -print -quit | grep -q .; then
  echo 'STATIC-FOUT: privébestanden mogen niet in de repository staan.' >&2
  exit 1
fi

if grep -R -n -E 'compress[[:space:]]*=' hosts profiles; then
  echo 'STATIC-FOUT: Btrfs-compressie is niet de bedoelde configuratie.' >&2
  exit 1
fi

printf 'STATIC-OK: shell-syntaxis en bedoelde fleet-instellingen zijn gecontroleerd.\n'
