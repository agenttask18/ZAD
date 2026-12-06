# ZAD — Zero-Age Debian / XFCE

> **ZAD** = **Z**ero-**A**ge **D**ebian — a minimal, opinionated Debian (stable) live ISO
> built around the **XFCE** desktop, assembled from scratch with `debootstrap` + `live-build`.

- **Version:** 0.1.0
- **Architecture:** amd64
- **Base:** Debian stable (bookworm-era)
- **Desktop:** XFCE4 + LightDM (GTK greeter)
- **Status:** Alpha — built and bootable on the author's machine

---

## Table of contents

1. [What is ZAD?](#what-is-zad)
2. [Feature set](#feature-set)
3. [Repository layout](#repository-layout)
4. [Prerequisites](#prerequisites)
5. [Building the ISO](#building-the-iso)
6. [Customizing ZAD](#customizing-zad)
7. [Installing to disk](#installing-to-disk)
8. [Contributors](#contributors)
9. [License](#license)

---

## What is ZAD?

ZAD is a hand-rolled Debian live image. Instead of forking an existing distro,
it bootstraps a clean Debian rootfs with `debootstrap`, installs a curated
package set, applies an overlay of configuration files, and produces a bootable
hybrid ISO with `live-build`. The result is a small, fast, XFCE-based system
with sane defaults and no bloat.

## Feature set

- Debian **stable** base, amd64
- **XFCE4** desktop + `xfce4-goodies`
- **LightDM** with GTK greeter
- **PipeWire** audio (pipewire + pipewire-pulse + wireplumber)
- **NetworkManager** for networking
- **Firefox ESR** browser
- **Thunar** file manager, **Mousepad** editor, **Ristretto** image viewer
- **btop** system monitor, **openssh-server**, **ufw**, **chrony**
- Fonts: JetBrains Mono, Noto core; **Papirus** icons, **Arc** theme
- Overlay-driven configuration (everything under `overlay/` is copied into the rootfs)

## Repository layout

```
zad/
├── Makefile            # build orchestration
├── overlay/            # files copied into the rootfs (etc/, usr/)
├── packages/           # custom .deb packages (os-report, os-zad-look)
├── branding/           # branding assets
├── iso-manual/         # manual ISO tweaks
├── rootfs/             # generated Debian rootfs (gitignored)
├── iso/                # generated ISO output (gitignored)
├── iso-staging/        # live-build staging (gitignored)
└── zad-*.iso           # built ISO (gitignored, published as release asset)
```

## Prerequisites

- A Debian/Ubuntu host (builds use `pkexec`, so a polkit agent is required)
- `debootstrap`, `live-build`, `xorriso`, `squashfs-tools`
- Root privileges via `pkexec` (no passwordless sudo assumed)

Install build deps (Debian/Ubuntu):

```sh
sudo apt install debootstrap live-build xorriso squashfs-tools
```

## Building the ISO

```sh
# 1. Bootstrap a fresh Debian rootfs
make bootstrap

# 2. Install the curated package set into the rootfs
make packages

# 3. Apply the overlay + build the ISO
make image
```

Or build everything in one go:

```sh
make all
```

Clean everything (removes rootfs + iso dirs):

```sh
make clean
```

The final ISO lands in `iso/live-image-amd64.hybrid.iso`.

## Customizing ZAD

- **Packages:** edit the `apt install` list in the `packages` target of `Makefile`.
- **Config files:** drop files under `overlay/etc/` or `overlay/usr/` — they are
  copied verbatim into the rootfs by the `overlay` target.
- **Custom packages:** add `.deb` files under `packages/` and install them in
  the `packages` target.
- **Branding:** replace assets in `branding/`.

## Installing to disk

ZAD is a **live** image. Boot it from USB and use the Debian installer
(`debian-installer live`) included in the image to install to disk, or run it
live for testing.

## Contributors

- **Junayet Kawsar** — author & maintainer ([@Junayet-Kawsar](https://github.com/Junayet-Kawsar))
- **OpenCode** — AI-assisted development, documentation & tooling

## License

This project is released under the **MIT License**. See `LICENSE` for details.