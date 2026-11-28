#!/usr/bin/env bash
# One-time setup: make the EMPTY mountpoint immutable.
#
# Why: after a reboot Docker restarts containers before you unlock the NAS. Without
# this, they would quietly create fresh, empty data dirs on the SD/NVMe root disk
# (a new Nextcloud, an empty vault...). With the mountpoint immutable, those bind
# mounts fail, the containers stay down, and unlock-nas.sh starts them once real data
# is mounted.
set -euo pipefail
MNT=${1:-/srv/nas}

[[ $EUID -eq 0 ]] || { echo "Run as root" >&2; exit 1; }
if mountpoint -q "$MNT"; then
  echo "$MNT is mounted. Unmount it first; the guard goes on the empty directory." >&2
  exit 1
fi
mkdir -p "$MNT"
[[ -z "$(ls -A "$MNT")" ]] || { echo "$MNT is not empty" >&2; exit 1; }
chattr +i "$MNT"
lsattr -d "$MNT"
echo "Guard set. Unlocked data will mount on top of it normally."
