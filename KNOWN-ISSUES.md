# Known issues — ZAD 0.2.0 (amd64)

> **Short version: the `zad-0.2.0-amd64.iso` release asset does not boot.**
> The root filesystem inside it is intact; the boot chain around it is not.
> Verified by booting the published ISO in QEMU/KVM on 2026-12-07 — captures in
> [`docs/boot/`](docs/boot/).

| # | Defect | Symptom | Evidence |
|---|---|---|---|
| 1 | No BIOS (x86) El Torito entry | BIOS: `No bootable device` | `docs/boot/01-*` |
| 2 | No `grub.cfg` on the medium | UEFI: bare `grub>` prompt | `docs/boot/02-*` |
| 3 | Truncated initramfs (no live-boot) | `Kernel panic — Attempted to kill init` | `docs/boot/03-*` |
| 4 | No X server (`xserver-xorg`, `xinit`) | boots to text login, no GUI | `docs/boot/04-*` |
| 5 | No live user / no autologin | nothing to log in as | `docs/boot/04-*` |

Root cause: the package set never installed `live-boot`, `live-config`,
`xserver-xorg` or `xinit`, and the image was built on a host at 97% disk usage,
which truncated the initramfs. It was published without a boot test.

---

## 1. No BIOS (legacy) boot record — UEFI only

The El Torito boot catalog contains exactly one entry, platform `UEFI`, image
`/efi.img`. There is no `x86` (BIOS) entry at all.

```
$ xorriso -indev zad-0.2.0-amd64.iso -report_el_torito plain
El Torito images   :   N  Pltf  B   Emul  Ld_seg  Hdpt  Ldsiz         LBA
El Torito boot img :   1  UEFI  y   none  0x0000  0x00   5760          55
El Torito img path :   1  /efi.img
```

Booting through SeaBIOS (a BIOS machine) gives
`Boot failed: Could not read from CDROM (code 0009)` → `No bootable device`.

**Why `file` lies here:** `file` reports "bootable" because an El Torito record
exists — it does not check that the record is a BIOS one.

## 2. No `grub.cfg` on the ISO

GRUB's EFI image loads, then falls through to a bare `grub>` prompt instead of a
boot menu. There is no `grub.cfg` anywhere on the medium:

```
$ xorriso -indev zad-0.2.0-amd64.iso -find / -name 'grub.cfg'
(no output)
```

The ISO does ship `/boot/vmlinuz`, `/boot/initrd.img` and
`/live/filesystem.squashfs`, so the payload is present — only the menu and the
hand-off are missing.

## 3. Truncated initramfs

`/boot/initrd.img` is 35 MB of **kernel modules only**: no `/init` payload, no
`/scripts`, no live-boot. Handing the kernel that initrd stops at:

```
/init: line 249: can't open '/scripts/live': No such file or directory
Kernel panic - not syncing: Attempted to kill init! exitcode=0x00000200
```

A Debian live initramfs is ~50–60 MB and contains `/scripts/live`,
`/lib/live/boot/*` and busybox. This one was cut short — consistent with the
build host sitting at 97% disk usage.

## 4. No X server installed

`xfce4`, `lightdm` and 37 `xfce4-*` binaries are installed, but the X server is
not:

```
$ grep -E "^Package: (xserver-xorg|xserver-xorg-core|xinit|live-boot|live-config)$" \
      var/lib/dpkg/status
(no output)
```

Consequence, verified with a repaired initramfs: systemd starts, reaches
`graphical.target`, `lightdm.service` **fails**, and the machine lands on
`debian login:` on tty1. There is no GUI to show, which is why this release has
no desktop screenshots.

## 5. No live user, no autologin

The image's `/etc/passwd` has `root` and `nobody` only; there is no `user`,
no `zad`, and `lightdm.conf` has empty `[Seat:*]` sections (no
`autologin-user`). Even with an X server, a live image that boots to a password
prompt with no account is not usable.

## What is *not* broken

`/live/filesystem.squashfs` (1,485,139,968 bytes inside the ISO) is a valid,
complete squashfs 4.0 filesystem, and its userspace boots:

```
$ unsquashfs -s filesystem.squashfs
Found a valid SQUASHFS 4:0 superblock ...
Filesystem size 1485137765 bytes (1416.34 Mbytes)

Linux debian 6.12.117+deb13-amd64 #1 SMP PREEMPT_DYNAMIC Debian 6.12.117-1
502 packages installed
```

So the work is not lost — the assembly is, until the boot chain is regenerated.

---

## How to fix (0.2.1)

Requires a host with **≥ 10 GB free** (`/` was at 97% when 0.2.0 was built).

1. **Package set** — the `Makefile` in this repo now installs what was missing:
   `xserver-xorg`, `xserver-xorg-core`, `xinit`, `live-boot`, `live-config`,
   `live-config-systemd`.
2. **Both bootloaders** — `lb config` now passes
   `--bootloader "syslinux,grub-efi"` so a BIOS record *and* a UEFI record are
   written, and `--iso-volume ZAD` so the medium is identifiable.
3. **A live user** — overlay must ship `/etc/lightdm/lightdm.conf` with
   `autologin-user=zad` (or the live-build `--bootappend-live` user hook).
4. **Rebuild**: `make bootstrap && make packages && make overlay && make image`.
5. **Boot-test both firmwares** before tagging:

   ```bash
   qemu-system-x86_64 -enable-kvm -m 2048 -cdrom iso/live-image-amd64.hybrid.iso -boot d
   qemu-system-x86_64 -enable-kvm -m 2048 -bios /usr/share/OVMF/OVMF.fd \
     -cdrom iso/live-image-amd64.hybrid.iso -boot d
   ```

   Also assert the medium is what you think it is:

   ```bash
   xorriso -indev iso/live-image-amd64.hybrid.iso -report_el_torito plain   # expect x86 AND UEFI
   xorriso -indev iso/live-image-amd64.hybrid.iso -find / -name grub.cfg    # expect a hit
   ```

## Release status

`v0.2.0` is published as a **pre-release** with a warning banner on the release
page and a matching warning at the top of the README. The asset stays up because
the checksum and the squashfs are still useful for debugging, but it is not a
usable live image.
