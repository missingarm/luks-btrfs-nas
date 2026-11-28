#!/usr/bin/env bash
# Unlock a multi-disk LUKS + btrfs NAS after reboot, mount it, then start the stack.
# The passphrase is typed by hand and never stored. A stolen Pi or disk stays encrypted.
#
#   sudo unlock-nas.sh
set -euo pipefail

CONF=/etc/nas.conf
[[ $EUID -eq 0 ]] || { echo "Run as root" >&2; exit 1; }
[[ -r $CONF ]] || { echo "Missing $CONF (see nas.conf.example)" >&2; exit 1; }
# shellcheck source=/dev/null
source "$CONF"

if mountpoint -q "$NAS_MOUNT"; then
  echo "$NAS_MOUNT already mounted."
else
  read -rsp "NAS passphrase: " PASS; echo
  trap 'unset PASS' EXIT

  first=""
  for uuid in "${NAS_LUKS_UUIDS[@]}"; do
    name="nas-${uuid:0:8}"
    first=${first:-$name}
    if [[ -e /dev/mapper/$name ]]; then
      echo "  $name already open"
      continue
    fi
    printf '%s' "$PASS" | cryptsetup open --key-file=- "/dev/disk/by-uuid/$uuid" "$name"
    echo "  opened $name"
  done
  unset PASS

  btrfs device scan >/dev/null
  # The empty mountpoint is chattr +i (guard-mountpoint.sh); mounting on top still works
  mount -t btrfs -o "$NAS_MOUNT_OPTS" "/dev/mapper/$first" "$NAS_MOUNT"
  echo "Mounted $NAS_MOUNT"
  btrfs filesystem usage -T "$NAS_MOUNT" | head -n 8
fi

# Optional: start containers that failed while the NAS was locked
if [[ -n "${STACK_DIR:-}" ]]; then
  read -ra profiles <<< "${STACK_PROFILES:-}"
  docker compose --project-directory "$STACK_DIR" "${profiles[@]}" up -d
  echo "Stack is up."
fi
