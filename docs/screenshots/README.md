# Screenshots — ZAD 0.2.1

These captures are from the published 0.2.1 ISO. The 0.3.0 build changes the
build system, the accent system and the version string in the menu; the panel
layout and the desktop composition are the same.

Every image here is an **unedited screenshot of a real virtual machine booting
`zad-0.2.1-amd64.iso`** (SHA-256 `b1771ad5…`) on 2026-12-07, captured with
QEMU/KVM's HMP `screendump` command. Nothing is a mock-up, a render, or another
distribution.

| File | Firmware | What it shows |
|---|---|---|
| `01-grub-menu-bios.png` | BIOS (SeaBIOS) | The ZAD boot menu: three live entries, the installer submenu, and "Boot the first hard disk" |
| `02-live-desktop.png` | BIOS | The live XFCE desktop — panel, wallpaper, desktop icons, no configuration |
| `03-live-terminal.png` | UEFI (OVMF) | The running system: kernel, `Debian GNU/Linux 13 (trixie)`, firmware vendor `Debian distribution of EDK II`, memory, and live-boot's `9990-main.sh` present |
| `04-installer-language.png` | BIOS | Debian installer (d-i), first screen — language selection |
| `05-installer-location.png` | BIOS | d-i location screen, reached by actually pressing Enter on "English" |
| `06-installer-graphical.png` | BIOS | The same installer in GTK mode (**Graphical install**) |
| `07-grub-menu-uefi.png` | UEFI (OVMF) | The identical menu, loaded from the UEFI boot record of the same medium |

The live desktop was also booted end-to-end under UEFI (kernel → live-boot →
squashfs → LightDM → XFCE), which is where `03` comes from — the guest in that
capture reports OVMF as its firmware vendor.

## How they were taken

```bash
qemu-system-x86_64 -enable-kvm -m 1600 -smp 2 \
  -cdrom zad-0.2.1-amd64.iso -boot d \
  -vga std -display none -monitor unix:/tmp/zadmon.sock,server,nowait

# then, over the monitor socket:
#   screendump /tmp/shot.ppm      (converted to PNG, not retouched)
#   sendkey ret / down / ...      (real key presses; nothing is scripted inside the guest)
```

UEFI runs use the same command with the firmware supplied as pflash:

```bash
qemu-system-x86_64 -enable-kvm -m 1600 -smp 2 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS_4M.fd \
  -cdrom zad-0.2.1-amd64.iso -boot d \
  -vga std -display none -monitor unix:/tmp/zadmon.sock,server,nowait
```

## A note on the installer screenshots

The installer in this image is the **real Debian installer (d-i)** — the same
udebs, the same screens, the same `linux`/`initrd.gz` that `debian.org` ships at
`dists/trixie/main/installer-amd64/current/images/netboot/`. ZAD does not
reimplement an installer; it ships Debian's, wired into its own boot menu.

Because the medium carries no package repository, the installer downloads the
package set from a Debian mirror during the install — the same behaviour as
`debian-13.x.x-amd64-netinst.iso`, and the reason it asks for a network
connection.

## History

`docs/boot/` keeps the five captures from 0.2.0, the release that did not boot.
They are left in place as the "before": `No bootable device`, a bare `grub>`
prompt, and a kernel panic on a truncated initramfs.
