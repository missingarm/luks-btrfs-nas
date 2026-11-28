# luks-btrfs-nas

**Turn a pile of SSDs into one encrypted, checksummed, compressed storage pool on a Raspberry Pi (or any Linux box), unlocked by hand and never with a stored key.**

```
 /dev/sda ─ LUKS2 ─┐
 /dev/sdb ─ LUKS2 ─┼─► btrfs pool (zstd, metadata raid1) ─► /srv/nas
 /dev/sdc ─ LUKS2 ─┘          ▲
                              └─ empty mountpoint is chattr +i
```

## The problem this solves

Encrypting a home server's disks is easy. Living with it is the hard part:

1. **Where does the key go?** If it sits in `/etc/crypttab` on the same box, a stolen Pi unlocks itself. Here the passphrase is typed after each reboot and is never written to disk.
2. **Docker races the unlock.** After a reboot, containers with `restart: unless-stopped` start *before* you unlock. Their bind mounts land on the empty mountpoint, so you get a brand-new empty Nextcloud or password vault on the root disk. Worse, it can quietly diverge from your real data.
   **Fix:** the empty mountpoint is made **immutable** (`chattr +i`). Containers fail loudly instead of forking your data. Once the pool mounts on top, `unlock-nas.sh` starts them.
3. **Many disks, one prompt.** All LUKS volumes share a passphrase. The script reads it once, pipes it to each `cryptsetup open` through stdin (never argv, so it doesn't show in `ps`), then unsets it.

## Usage

```bash
git clone https://github.com/missingarm/luks-btrfs-nas && cd luks-btrfs-nas
# First time: follow SETUP.md to encrypt disks and create the pool
sudo cp nas.conf.example /etc/nas.conf && sudo chmod 600 /etc/nas.conf
sudo install -m 750 unlock-nas.sh /usr/local/sbin/unlock-nas.sh

# After every reboot:
sudo unlock-nas.sh
```

```
NAS passphrase:
  opened nas-1a2b3c4d
  opened nas-5e6f7a8b
Mounted /srv/nas
Overall:
    Device size:   1.36TiB
    Used:          ...
Stack is up.
```

## Files

| File | What it does |
|---|---|
| [`SETUP.md`](SETUP.md) | One-time: LUKS2 (argon2id), btrfs pool, Pi-specific cipher notes, header backups, scrub routine |
| [`guard-mountpoint.sh`](guard-mountpoint.sh) | Makes the empty mountpoint immutable |
| [`unlock-nas.sh`](unlock-nas.sh) | Idempotent unlock → mount → (optional) `docker compose up` |
| [`nas.conf.example`](nas.conf.example) | Disk UUIDs, mount options, optional compose project |

## Threat model

| Protects against | Doesn't protect against |
|---|---|
| Stolen Pi or pulled disks | An attacker with root on the *running*, unlocked system |
| Disks sold or RMA'd without wiping | Evil-maid tampering with the boot disk (the root fs is not encrypted) |
| Silent bit-rot (btrfs checksums + scrub) | Losing a disk with `-d single` (use `-d raid1` for redundancy) |

Used in [homelab](https://github.com/missingarm/homelab).

## Credits

Maintained by [@missingarm](https://github.com/missingarm), with contributions from [@Alh1nai](https://github.com/Alh1nai). Part of the [homelab](https://github.com/missingarm/homelab).

## License

MIT
