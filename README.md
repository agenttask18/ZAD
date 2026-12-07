<div align="center">

# ZAD — Zero-Age Debian

**A small, readable Debian *stable* live image with XFCE — assembled by hand with `debootstrap`, `mksquashfs` and `xorriso`, and boot-tested in public under both BIOS and UEFI.**

[![Latest release](https://img.shields.io/github/v/release/agenttask18/ZAD?style=for-the-badge&label=release)](https://github.com/agenttask18/ZAD/releases)
[![Downloads](https://img.shields.io/github/downloads/agenttask18/ZAD/total?style=for-the-badge)](https://github.com/agenttask18/ZAD/releases)
[![Base](https://img.shields.io/badge/base-Debian%2013-a80030?style=for-the-badge&logo=debian&logoColor=white)](#whats-inside)
[![Desktop](https://img.shields.io/badge/desktop-XFCE-2284f2?style=for-the-badge&logo=xfce&logoColor=white)](#whats-inside)
[![Boot](https://img.shields.io/badge/boot-BIOS%20%2B%20UEFI-2ea44f?style=for-the-badge)](#boot-and-install)
[![Status](https://img.shields.io/badge/status-boots%20to%20desktop-2ea44f?style=for-the-badge)](#known-issues)

</div>

---

## ⬇ Download

<div align="center">

### **[⬇&nbsp;&nbsp;Download ZAD 0.2.1 — amd64 (845 MiB)](https://github.com/agenttask18/ZAD/releases/download/v0.2.1/zad-0.2.1-amd64.iso)**

</div>

| | |
|---|---|
| **File** | [`zad-0.2.1-amd64.iso`](https://github.com/agenttask18/ZAD/releases/download/v0.2.1/zad-0.2.1-amd64.iso) |
| **Size** | 885,506,048 bytes (845 MiB) |
| **SHA-256** | [`b1771ad5d0b0fc5757db7533438c63b4bb999a1853dd7212ac2f027cd97edae8`](https://github.com/agenttask18/ZAD/releases/download/v0.2.1/zad-0.2.1-amd64.iso.sha256) |
| **Boots on** | BIOS (legacy) **and** UEFI — verified in QEMU/KVM, see [screenshots](#screenshots) |
| **Live login** | user `user`, password `live` (autologin; `sudo` needs no password) |
| **Release page** | [github.com/agenttask18/ZAD/releases/tag/v0.2.1](https://github.com/agenttask18/ZAD/releases/tag/v0.2.1) |

Verify the download before writing anything to a disk:

```bash
sha256sum zad-0.2.1-amd64.iso
# b1771ad5d0b0fc5757db7533438c63b4bb999a1853dd7212ac2f027cd97edae8  zad-0.2.1-amd64.iso
```

### Write it to a USB stick

```bash
lsblk                                   # find the stick — /dev/sdX
sudo dd if=zad-0.2.1-amd64.iso of=/dev/sdX bs=8M status=progress oflag=sync
```

> [!IMPORTANT]
> `of=/dev/sdX` overwrites the **whole device**. Check the letter with `lsblk` first.
> The image is a hybrid: the same file boots from a USB stick on BIOS and UEFI
> machines, and it also works as a DVD/VM ISO.

---

## Screenshots

Every image below is an **unedited capture of this exact ISO** booting in
QEMU/KVM on 2026-12-07, taken with QEMU's `screendump` over the monitor socket.
No mock-ups, no renders, no other distribution. Method and full command lines:
[`docs/screenshots/README.md`](docs/screenshots/README.md).

| | |
|---|---|
| ![](docs/screenshots/01-grub-menu-bios.png) | ![](docs/screenshots/02-live-desktop.png) |
| **Boot menu over BIOS** — live entries, an installer submenu, and "boot the first hard disk" | **Live XFCE desktop** — panel, wallpaper and desktop icons, no configuration needed |
| ![](docs/screenshots/03-live-terminal.png) | ![](docs/screenshots/07-grub-menu-uefi.png) |
| **The running system** — kernel, `Debian GNU/Linux 13 (trixie)`, OVMF firmware, live-boot scripts present | **The same menu over UEFI** — same medium, same menu, different firmware |

Installer, all from the same medium:

| | | |
|---|---|---|
| ![](docs/screenshots/04-installer-language.png) | ![](docs/screenshots/05-installer-location.png) | ![](docs/screenshots/06-installer-graphical.png) |
| Debian installer — language | Debian installer — location | The GTK (graphical) variant |

---

## What ZAD is

ZAD is not a remix of someone else's ISO, and it is not a wrapper around a
netboot image. It is assembled in four explicit stages, all in this repository:

1. **`debootstrap`** lays down a Debian *stable* root filesystem.
2. **`chroot` + `apt`** adds exactly the package set in `scripts/fix-rootfs.sh` —
   live-boot, live-config, the X server, XFCE, and a live user.
3. **`mksquashfs`** packs it into `filesystem.squashfs` (gzip, 128 KiB blocks)
   after `overlay/` is copied over it.
4. **`xorriso`** writes a hybrid ISO: a BIOS El Torito entry, a UEFI El Torito
   entry, and a GRUB menu with the live sessions plus Debian's own installer.

| | |
|---|---|
| **Version** | 0.2.1 |
| **Architecture** | amd64 (x86-64) |
| **Base** | Debian 13 (`trixie`), stable |
| **Kernel** | `6.12.117+deb13-amd64` |
| **Desktop** | XFCE 4, LightDM with autologin |
| **Packages installed** | 575 |
| **Root filesystem** | squashfs 4.0, gzip, 633 MiB / 141,043 files |
| **Boot** | BIOS **+** UEFI, both verified |
| **Installer** | Debian installer (d-i), text **and** graphical |
| **Status** | boots to a desktop; alpha but usable |

---

## Boot and install

The GRUB menu offers:

- **Live XFCE** — the normal live session.
- **Live XFCE (safe graphics, `nomodeset`)** — for GPUs the kernel mis-drives.
- **Live XFCE (verbose boot)** — no `quiet`, for when something goes wrong.
- **Install ZAD on this computer** — a submenu with **Graphical install**,
  **Text install**, and an **Expert / rescue shell**.
- **Boot the first hard disk** — leaves the medium without removing it.

> [!NOTE]
> The installer is Debian's real installer — the same `linux`/`initrd.gz` that
> `debian.org` publishes under
> `dists/trixie/main/installer-amd64/current/images/netboot/`. ZAD ships it and
> wires it into its own menu; it does not reimplement it.
> Because it is the **netboot** flavour, it fetches packages from a Debian
> mirror while installing: it needs a network connection, exactly like
> `debian-13.x.x-amd64-netinst.iso`.

---

## What's inside

Confirmed against `var/lib/dpkg/status` inside the shipped squashfs:

| Component | Package(s) |
|---|---|
| Live framework | `live-boot`, `live-boot-initramfs-tools`, `live-config`, `live-config-systemd` |
| Display | `xserver-xorg` (+ `-core`, `-video-all`, `-input-all`), `xinit`, `dbus-x11` |
| Desktop | `xfce4`, `xfce4-panel`, `xfce4-session`, `xfce4-terminal`, `thunar` |
| Session | `lightdm`, `lightdm-gtk-greeter`, `polkitd`, `pkexec`, `sudo` |
| Theme / icons | Arc, Papirus |
| Network | `network-manager` |
| Audio | `pipewire`, `pipewire-pulse`, `wireplumber` |
| Browser | `firefox-esr` |
| System | `btop`, `openssh-server`, `ufw`, `chrony` |

The live account is `user` / `live`, member of `sudo`, `audio`, `video`,
`plugdev`, with `sudo` set to NOPASSWD. LightDM logs it in automatically.

---

## Build from source

Requirements: a Debian/Ubuntu host with `debootstrap`, `mksquashfs`
(`squashfs-tools`), `xorriso`, `grub-mkimage` (`grub-pc-bin` **and**
`grub-efi-amd64-bin`), `mtools`, ~6 GB free, and root for two steps.

```bash
git clone https://github.com/agenttask18/ZAD.git && cd ZAD

make bootstrap     # debootstrap a Debian 13 rootfs into ./rootfs
make packages      # chroot: live-boot, X server, XFCE, live user, initramfs
make squashfs      # apply ./overlay, pack ./build/filesystem.squashfs
make iso           # xorriso: hybrid BIOS+UEFI medium, then make verify
```

`make verify` is not decoration — it fails the build unless the medium actually
has a BIOS entry, a UEFI entry, a `grub.cfg`, both installer payloads, and
live-boot inside the squashfs:

```console
$ make verify
--- El Torito boot records (expect one BIOS, one UEFI) ---
El Torito boot img :   1  BIOS  y   none  0x0000  0x00      4        4194
El Torito boot img :   2  UEFI  y   none  0x0000  0x00  16384          98
--- boot menu on the medium ---
--- installer payload ---
--- live-boot inside the squashfs ---
verify: OK
```

`make boottest` boots the result under both firmwares:

```bash
qemu-system-x86_64 -enable-kvm -m 2048 -cdrom zad-0.2.1-amd64.iso -boot d
qemu-system-x86_64 -enable-kvm -m 2048 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/OVMF_VARS_4M.fd \
  -cdrom zad-0.2.1-amd64.iso -boot d
```

---

## Repository layout

```
ZAD/
├── Makefile                  # bootstrap → packages → squashfs → iso → verify
├── boot/grub/                # the GRUB menu and the config embedded in the cores
├── overlay/                  # files copied verbatim into the rootfs
│   ├── etc/lightdm/          #   autologin
│   ├── etc/xdg/xfce4/        #   panel layout, desktop backdrop, autostart
│   ├── usr/local/bin/        #   zad-wallpaper, zad-accent
│   └── usr/share/            #   wallpaper, theme
├── scripts/
│   ├── fix-rootfs.sh         #   chroot: packages, live user, initramfs
│   ├── make-squashfs.sh      #   ownership fix + overlay + mksquashfs
│   └── make-iso.sh           #   GRUB cores, FAT EFI image, xorriso
├── docs/screenshots/         # verified captures of this release
├── docs/boot/                # the 0.2.0 failure captures, kept as history
├── KNOWN-ISSUES.md           # everything still open, and everything fixed
└── README.md
```

`rootfs/`, `build/` and `*.iso` are build artifacts and are gitignored. The ISO is
published as a **release asset**, not committed: GitHub's per-file git limit is
100 MB, and release assets allow 2 GB.

---

## Known issues

Full detail, with commands and evidence, in **[KNOWN-ISSUES.md](KNOWN-ISSUES.md)**.

| # | Limitation | Effect |
|---|---|---|
| 1 | Installer needs a network | it is the netboot flavour; it downloads packages while installing |
| 2 | No persistence | the live session runs from a ramdisk copy; changes are lost |
| 3 | Password `live` is public | fine for a live medium, never for an installed system |
| 4 | Graphical install not driven to completion | it boots and runs; only the text installer was stepped through |
| 5 | Secure Boot not signed for | disable it, or re-sign the medium, on enforcing machines |

Fixed in 0.2.1 (all five defects reported against 0.2.0, plus four found while
fixing them): no BIOS boot record, no `grub.cfg`, a truncated initramfs, no X
server, no live user, `/etc` and `/usr` owned by uid 1000, an invented panel
schema, a wallpaper script that exited on its first poll, and an EFI image that
firmware refused to mount. Each one is documented in `KNOWN-ISSUES.md` with the
command that proves it.

---

## Roadmap

- [x] Bootable hybrid medium: BIOS + UEFI, one file
- [x] Live user with autologin, working desktop, real wallpaper
- [x] Debian installer wired into the menu (text + graphical)
- [x] `make verify` that fails on a malformed medium
- [ ] Persistence partition support
- [ ] Full graphical install driven end-to-end in CI
- [ ] arm64 image

---

## Credits

The Debian Project — `debootstrap`, `live-boot`, `live-config`, the archive and
the installer are theirs; ZAD is a thin, opinionated assembly of that work.
XFCE, Arc, Papirus and Debian artwork keep their original licences.

<div align="center">
<sub>ZAD — Zero-Age Debian · built by hand, boot-tested in public</sub>
</div>
