<div align="center">

# ZAD — Zero-Age Debian

**A minimal, opinionated Debian *stable* live image built around XFCE — assembled from scratch with `debootstrap` + `live-build`.**

[![Latest release](https://img.shields.io/github/v/release/agenttask18/ZAD?include_prereleases&style=for-the-badge&label=release)](https://github.com/agenttask18/ZAD/releases)
[![Downloads](https://img.shields.io/github/downloads/agenttask18/ZAD/total?style=for-the-badge)](https://github.com/agenttask18/ZAD/releases)
[![Base](https://img.shields.io/badge/base-Debian%20stable-a80030?style=for-the-badge&logo=debian&logoColor=white)](#whats-inside)
[![Desktop](https://img.shields.io/badge/desktop-XFCE-2284f2?style=for-the-badge&logo=xfce&logoColor=white)](#whats-inside)
[![Arch](https://img.shields.io/badge/arch-amd64-4d4d4d?style=for-the-badge)](#whats-inside)
[![Status](https://img.shields.io/badge/status-broken%20build-critical?style=for-the-badge)](#known-issues)

</div>

---

> [!WARNING]
> **The published `v0.2.0` ISO does not boot yet.**
> The root filesystem inside it is complete and valid, but the boot chain is not:
> no BIOS boot record, no `grub.cfg`, and the initramfs has no live-boot.
> Every claim below is verified in QEMU/KVM — see **[KNOWN-ISSUES.md](KNOWN-ISSUES.md)**
> and the boot evidence in [`docs/boot/`](docs/boot/).
> A rebuild on a host with free disk is required before this image is usable.

---

## ⬇ Download

<div align="center">

### **[⬇&nbsp;&nbsp;Download ZAD 0.2.0 — amd64 (1.44 GiB)](https://github.com/agenttask18/ZAD/releases/download/v0.2.0/zad-0.2.0-amd64.iso)**

</div>

| | |
|---|---|
| **File** | [`zad-0.2.0-amd64.iso`](https://github.com/agenttask18/ZAD/releases/download/v0.2.0/zad-0.2.0-amd64.iso) |
| **Size** | 1,548,275,712 bytes (1.44 GiB) |
| **SHA-256** | [`4a6c557b6645816f38e5ce1c38f868d024a0de5727019fb6b8760c0a10377a87`](https://github.com/agenttask18/ZAD/releases/download/v0.2.0/zad-0.2.0-amd64.iso.sha256) |
| **Release page** | [github.com/agenttask18/ZAD/releases/tag/v0.2.0](https://github.com/agenttask18/ZAD/releases/tag/v0.2.0) |
| **Source** | [`v0.2.0` tag](https://github.com/agenttask18/ZAD/tree/v0.2.0) |

Verify before writing anything to a disk:

```bash
sha256sum zad-0.2.0-amd64.iso
# 4a6c557b6645816f38e5ce1c38f868d024a0de5727019fb6b8760c0a10377a87  zad-0.2.0-amd64.iso
```

### Write to a USB stick

```bash
lsblk                                  # find your stick — /dev/sdX
sudo dd if=zad-0.2.0-amd64.iso of=/dev/sdX bs=8M status=progress oflag=sync
```

> [!IMPORTANT]
> `of=/dev/sdX` overwrites the **whole device**. Double-check the letter with `lsblk` first.

---

## Table of contents

- [What ZAD is](#what-zad-is)
- [Screenshots](#screenshots)
- [What's inside](#whats-inside)
- [Build from source](#build-from-source)
- [Repository layout](#repository-layout)
- [Known issues](#known-issues)
- [Roadmap](#roadmap)

---

## What ZAD is

ZAD is not a remix of someone else's ISO and it is not a netboot installer wrapper.
It is a live image assembled in three explicit stages:

1. **`debootstrap`** lays down a minimal Debian *stable* root filesystem by hand.
2. **`chroot` + `apt`** adds exactly the packages listed in the `Makefile` — nothing metapackage-sized beyond XFCE.
3. **`lb build`** turns that tree into a bootable hybrid image.

The point is a desktop you can read end-to-end: 502 packages, one build file, one overlay.

| | |
|---|---|
| **Version** | 0.2.0 |
| **Architecture** | amd64 (x86-64) |
| **Base** | Debian stable (`13`, trixie-era) |
| **Kernel** | `6.12.117+deb13-amd64` |
| **Desktop** | XFCE 4 + LightDM (GTK greeter) |
| **Packages installed** | 502 |
| **Root filesystem** | squashfs 4.0, gzip, 1,416 MiB |
| **Boot** | ⚠️ UEFI record only, no `grub.cfg` — does not boot ([details](KNOWN-ISSUES.md)) |
| **Status** | alpha, **unbootable as published** |

---

## Screenshots

The 0.2.0 image currently stops before a desktop, so there is **no desktop screenshot to show** — publishing a mock-up would be dishonest. What is published instead is the actual, unedited evidence, captured by booting the shipped ISO in QEMU/KVM:

| Capture | What it proves |
|---|---|
| [`01-bios-no-bootable-device.png`](docs/boot/01-bios-no-bootable-device.png) | BIOS firmware finds no boot entry: `Boot failed: Could not read from CDROM (code 0009)` → `No bootable device` |
| [`02-uefi-grub-prompt.png`](docs/boot/02-uefi-grub-prompt.png) | UEFI loads GRUB, which has no `grub.cfg` to read and drops to a bare `grub>` prompt |
| [`03-kernel-panic-live-scripts-missing.png`](docs/boot/03-kernel-panic-live-scripts-missing.png) | Booted by hand: `/init: line 249: can't open '/scripts/live'` → `Kernel panic — Attempted to kill init` |
| [`04-boots-to-text-login.png`](docs/boot/04-boots-to-text-login.png) | With a repaired initramfs the same rootfs does boot systemd and reach `graphical.target` — but lands on a text login, because no X server is installed |
| [`05-userspace-shell-ok.png`](docs/boot/05-userspace-shell-ok.png) | The userspace itself is healthy: `Linux debian 6.12.117+deb13-amd64`, 502 packages, shell usable |

Method for each capture: [`docs/boot/README.md`](docs/boot/README.md).
Desktop screenshots will be added in the release that actually boots — not before.

---

## What's inside

Confirmed against `var/lib/dpkg/status` inside the published squashfs:

| Component | Package(s) |
|---|---|
| Desktop | `xfce4`, `xfce4-goodies`, `thunar`, `mousepad`, `ristretto` |
| Display manager | `lightdm`, `lightdm-gtk-greeter` |
| Theme / icons | `arc-theme`, `papirus-icon-theme` |
| Fonts | `fonts-jetbrains-mono`, `fonts-noto-core` |
| Network | `network-manager` |
| Audio | `pipewire`, `pipewire-pulse`, `wireplumber` |
| Browser | `firefox-esr` |
| System | `btop`, `openssh-server`, `ufw`, `chrony` |
| **Missing (the bug)** | `xserver-xorg`, `xinit`, `live-boot`, `live-config` |

---

## Build from source

Requirements: a Debian/Ubuntu host, `debootstrap`, `live-build`, ~10 GB free, root (via `pkexec`).

```bash
git clone https://github.com/agenttask18/ZAD.git && cd ZAD

make bootstrap     # debootstrap a Debian stable rootfs into ./rootfs
make packages      # chroot + apt install the package set
make overlay       # copy ./overlay over the rootfs (branding, skel, configs)
make image         # live-build: assemble ./iso/live-image-amd64.hybrid.iso
```

**Boot-test before you publish.** A build that has not booted in QEMU must not be tagged:

```bash
# legacy BIOS firmware
qemu-system-x86_64 -enable-kvm -m 2048 -cdrom iso/live-image-amd64.hybrid.iso -boot d

# UEFI firmware
qemu-system-x86_64 -enable-kvm -m 2048 -bios /usr/share/OVMF/OVMF.fd \
  -cdrom iso/live-image-amd64.hybrid.iso -boot d
```

Both must reach the desktop before a tag is pushed.

---

## Repository layout

```
ZAD/
├── Makefile              # the whole build: bootstrap → packages → overlay → image
├── branding/             # logo, wallpaper, greeter artwork
├── overlay/              # files copied verbatim into the rootfs
│   ├── etc/xdg/xfce4/    #   panel, session and desktop defaults
│   ├── etc/skel/         #   default user dotfiles
│   └── usr/local/bin/    #   shipped helper scripts
├── packages/             # package list fragments
├── rootfs/               # (gitignored) debootstrapped tree
├── iso/                  # (gitignored) live-build working dir
├── docs/boot/            # verified boot evidence for the current release
├── KNOWN-ISSUES.md       # what is broken in 0.2.0 and how to fix it
└── README.md
```

The ISO itself is a build artifact and is **not** committed — `*.iso` is ignored and published as a release asset (GitHub's per-file git limit is 100 MB; release assets allow 2 GB).

---

## Known issues

Tracked in **[KNOWN-ISSUES.md](KNOWN-ISSUES.md)** with commands and evidence. Summary:

| # | Defect | Effect |
|---|---|---|
| 1 | No BIOS (x86) El Torito entry — UEFI image only | BIOS machines: `No bootable device` |
| 2 | No `grub.cfg` anywhere on the ISO | UEFI machines: bare `grub>` prompt |
| 3 | Truncated initramfs — no `/scripts`, no live-boot | `Kernel panic — Attempted to kill init` |
| 4 | `xserver-xorg` / `xinit` not installed | even when systemd boots: text login, no GUI |
| 5 | No live user, no autologin | nothing to log in as |

Root cause: the package set omitted `live-boot`, `live-config`, `xserver-xorg` and `xinit`, and the image was produced on a host at 97% disk usage, which truncated the initramfs. The 0.2.0 ISO was published without a boot test.

---

## Roadmap

- [x] Root filesystem, package set, XFCE overlay, branding
- [x] Publish as a release asset with checksums
- [ ] **0.2.1 — bootable**: add `live-boot`/`live-config`, `xserver-xorg`, `xinit`; generate `grub.cfg`; write both BIOS and UEFI boot records
- [ ] Live user with autologin, persistence partition support
- [ ] Desktop screenshots and a short screencast in this README
- [ ] CI: build + boot-test in QEMU on every tag

---

## Credits

Debian Project (`debootstrap`, `live-build`, the archive) — ZAD is a thin, opinionated assembly of their work.
XFCE, Arc, Papirus and the Debian artwork keep their original licences.

<div align="center">
<sub>ZAD — Zero-Age Debian · built by hand, boot-tested in public</sub>
</div>
