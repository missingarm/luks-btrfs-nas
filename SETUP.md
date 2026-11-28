# Encrypted multi-disk NAS: LUKS + btrfs

> ⚠️ These commands **erase** the disks you name. Triple-check device names with `lsblk -o NAME,SIZE,MODEL,SERIAL`.

## 1. Encrypt each disk

```bash
sudo apt install cryptsetup btrfs-progs
# Repeat for every disk (sda, sdb, ...). Use the same passphrase so one prompt unlocks all.
sudo cryptsetup luksFormat --type luks2 --pbkdf argon2id /dev/sdX
```

The Pi 5 (Cortex-A76) has ARMv8 crypto extensions, so the default `aes-xts-plain64` is fast. Check with `cryptsetup benchmark`. On a **Pi 4 or older** (no AES acceleration), use `--cipher xchacha20,aes-adiantum-plain64` instead. Adiantum is built for exactly that case.

## 2. Open them and create the pool

```bash
for d in sda sdb sdc; do
  uuid=$(sudo blkid -s UUID -o value /dev/$d)
  sudo cryptsetup open /dev/$d nas-${uuid:0:8}
done

# data: single (use all capacity) or raid1 (survive one disk loss). Metadata always raid1.
sudo mkfs.btrfs -L nas -d single -m raid1 /dev/mapper/nas-*
```

## 3. Guard the mountpoint and mount

```bash
sudo bash guard-mountpoint.sh /srv/nas
sudo mount -o compress=zstd:3,noatime /dev/mapper/nas-<first> /srv/nas
sudo mkdir -p /srv/nas/{media,nextcloud,vaultwarden}
```

## 4. Record the UUIDs

```bash
sudo blkid -t TYPE=crypto_LUKS -s UUID -o value
```
Put them in `/etc/nas.conf`. From now on `sudo unlock-nas.sh` does steps 2–3 for you.

## Maintenance

```bash
sudo btrfs scrub start /srv/nas          # monthly: verifies checksums
sudo btrfs device stats /srv/nas         # error counters per disk
sudo btrfs filesystem usage -T /srv/nas
```

Back up the LUKS headers somewhere safe and offline. A damaged header means the data is gone:
```bash
sudo cryptsetup luksHeaderBackup /dev/sdX --header-backup-file sdX-header.img
```
