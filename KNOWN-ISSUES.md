# Known issues — ZAD 0.2.1 (amd64)

> **Short version: `zad-0.2.1-amd64.iso` boots.** BIOS and UEFI both reach the
> GRUB menu, the live session reaches the XFCE desktop, and the Debian installer
> runs from the same medium. Nothing below is a blocker; the list is what a
> careful reader should still know.

Verified by booting the shipped ISO in QEMU/KVM on 2026-12-07. Every capture in
[`docs/screenshots/`](docs/screenshots/) comes from that ISO, unedited.

---

## Fixed in 0.2.1 (what was wrong with 0.2.0)

The five defects reported against 0.2.0, and what actually fixed each one.

### 1. No BIOS (legacy) boot record — fixed

0.2.0's El Torito catalog had a single `UEFI` entry, so SeaBIOS printed
`Boot failed: Could not read from CDROM (code 0009)`.

0.2.1 carries two entries, written by `xorriso` with an explicit GRUB core image
per platform (`scripts/make-iso.sh`):

```
$ xorriso -indev zad-0.2.1-amd64.iso -report_el_torito plain
El Torito images   :   N  Pltf  B   Emul  Ld_seg  Hdpt  Ldsiz         LBA
El Torito boot img :   1  BIOS  y   none  0x0000  0x00      4        4194
El Torito boot img :   2  UEFI  y   none  0x0000  0x00  16384          98
El Torito img path :   1  /boot/grub/i386-pc/eltorito.img
El Torito img path :   2  /boot/grub/efi.img
```

Note the `BIOS` platform on entry 1 — that is the field 0.2.0 was missing, and
the reason `file` calls an ISO "bootable" when it is not.

### 2. No `grub.cfg` on the medium — fixed

`/boot/grub/grub.cfg` is now part of the ISO tree, and both core images embed a
first-stage config (`boot/grub/early.cfg`) that locates it. The original
bootstrap used `search --set=root --file ...`, which returned nothing at that
stage (GRUB starts with `$root` and `$prefix` unset), so the medium dropped to a
`grub>` prompt. It now probes `(cd)`, `(cd0)`, `(cd1)` and `(hd0)` directly:

```
$ xorriso -indev zad-0.2.1-amd64.iso -find /boot/grub/grub.cfg
'/boot/grub/grub.cfg'
```

### 3. Truncated initramfs — fixed

0.2.0's initrd was 35 MB of kernel modules with no `/init` payload and no
`/scripts`, which panicked with
`/init: line 249: can't open '/scripts/live'`.

`live-boot-initramfs-tools` is installed and the initramfs is regenerated with
`MODULES=most`; it is now 40.7 MB and contains `/scripts/live` and the 22
`/lib/live/boot/*` scripts. `make verify` extracts the squashfs out of the ISO
and asserts those files are present, so the failure cannot ship silently again.

### 4. No X server — fixed

`xserver-xorg`, `xserver-xorg-core`, `xserver-xorg-video-all`,
`xserver-xorg-input-all`, `xinit`, `dbus-x11` and `polkitd` are installed. The
session reaches a live XFCE desktop (see `02-live-desktop.png`).

### 5. No live user, no autologin — fixed

`user` / `live` is created at build time, with `sudo` NOPASSWD, and LightDM
autologs into it. The desktop appears without typing anything.

---

## Defects found *while* fixing 0.2.1

These were not in the original report; each one was found by boot-testing and
looking at the screen, and each would have shipped a subtly broken image.

### 6. `/etc` and `/usr` were owned by uid 1000

The 0.2.0 tree was assembled with `cp -a` from a directory owned by the build
user, so the two top-level directories ended up owned by uid 1000 while their
contents stayed root-owned. That is a privilege-escalation shape (any process
that becomes uid 1000 can replace `/etc/passwd`) and it broke real services:

```
Detected unsafe path transition /etc (owned by 1000) -> /etc/polkit-1 (owned by root)
```

Polkit refuses to canonicalise paths across an unsafe transition, so `pkexec`
and the policy layer misbehave. `scripts/make-squashfs.sh` now normalises
ownership of `/etc` and `/usr` before packing, and prints the result:

```
root:root 755 /home/kae_cilius/zad/rootfs/etc
root:root 755 /home/kae_cilius/zad/rootfs/usr
```

### 7. The default panel config was a made-up schema

`overlay/etc/xdg/xfce4/panel/default.xml` was a hand-written `<config>` document
with `<panels>`, `<plugin id="clock" format="...">` and an `<appearance>` block.
XFCE does not read that format. `xfce4-panel` reads an **xfconf channel**
document, and on the bogus file it aborted before drawing anything:

```
Failed to load the default configuration
Unknown start element "confi" ...
```

and popped an error dialog over the desktop. The file is now a real
`<channel name="xfce4-panel">` document with `panels` and `plugins` properties,
matching what `xfconf-query -c xfce4-panel -l` actually produces.

### 8. The wallpaper never applied

Two separate bugs in `zad-wallpaper`:

* `set -e` combined with `[ -n "$PROPS" ] && break` inside a polling loop — the
  first empty poll returns 1, which `set -e` treats as fatal, so the script
  exited before `xfdesktop` had created any backdrop nodes;
* monitor node names are driver-dependent (`monitor0` under vesa,
  `monitorVirtual-1` under the QEMU modesetting driver, `monitorVGA-1` on real
  hardware), so hard-coding one name is wrong.

The script no longer uses `set -e`; it polls for `last-image` for up to 20 s,
sets every node it finds, and creates a fallback node for each common monitor
name. `overlay/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml` also
seeds the backdrop channel so the first frame is already correct.

### 9. The squashfs stored its data uncompressed (1,416 MB → 633 MB)

0.2.0's squashfs reported `Data is compressed` but packed 1,416 MB of content
into it, because the build never actually passed a compressor and the files were
already-small ones that gained nothing. Building with
`mksquashfs -comp gzip -b 131072` produces a 633 MB filesystem from the same
tree — 141,043 files, `Data is compressed`, block size 128 KiB.

---

## Still open in 0.2.1

| # | Limitation | Detail |
|---|---|---|
| 1 | **The installer needs a network** | ZAD ships Debian's *netboot* installer (`dists/trixie/main/installer-amd64/current/images/netboot/`), not a full CD image. It fetches the package set from a mirror during install, exactly like `debian-13.x.x-amd64-netinst.iso`. With no link, the installer still runs and can be stepped through, but it cannot complete an install. |
| 2 | **No persistence** | The live session runs from a ramdisk copy; changes are lost at shutdown. `persistence` is not enabled on the kernel command line. |
| 3 | **Password `live` is public** | `user` has `sudo` NOPASSWD and the password is printed in the README. That is intentional for a live medium and unacceptable on an installed system — the installer asks you to set your own accounts, so do not carry the live credentials over. |
| 4 | **GUI installer unverified end-to-end** | The graphical installer boots to its first screen (`vga=788` is now in the menu entry, without which it powers the machine off). A full install was not driven through to completion in CI — only the text installer was stepped through past language and location. |
| 5 | **UEFI tested with OVMF only** | The UEFI path boots under QEMU's OVMF firmware. Secure Boot is not signed for, so on a machine with Secure Boot enforcing, it must be disabled or the ISO re-signed. |
| 6 | **amd64 only** | No arm64 or i386 build. |

---

## Reporting

Open an issue with the output of:

```bash
xorriso -indev zad-0.2.1-amd64.iso -report_el_torito plain
sha256sum zad-0.2.1-amd64.iso
```

and, if it does not boot, a screenshot of the first screen that goes wrong plus
the QEMU command line you used.
