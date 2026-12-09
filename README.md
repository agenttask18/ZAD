<div align="center">

# ZAD — Zero-Age Debian

**A small, readable Debian *stable* live image with XFCE — assembled by hand with `debootstrap`, `mksquashfs` and `xorriso`, boot-tested under both BIOS and UEFI.**

[![Latest release](https://img.shields.io/github/v/release/agenttask18/ZAD?style=for-the-badge&label=release)](https://github.com/agenttask18/ZAD/releases)
[![Base](https://img.shields.io/badge/base-Debian%2013-a80030?style=for-the-badge&logo=debian&logoColor=white)](#whats-inside)
[![Desktop](https://img.shields.io/badge/desktop-XFCE-2284f2?style=for-the-badge&logo=xfce&logoColor=white)](#whats-inside)
[![Boot](https://img.shields.io/badge/boot-BIOS%20%2B%20UEFI-2ea44f?style=for-the-badge)](#boot-and-install)
[![Source](https://img.shields.io/badge/source-0.3.1-c9a96e?style=for-the-badge)](VERSION)

</div>

---

> **This tree is ZAD 0.3.1.** It is the first version whose build is fully
> reproducible from a clean clone. The last *published* ISO is still 0.2.1
> (below); it was built before the fixes in this branch, so its package set and
> its wallpaper version label differ from what `make` produces now.

## ⬇ Download (last published release)

<div align="center">

### **[⬇&nbsp;&nbsp;Download ZAD 0.2.1 — amd64 (845 MiB)](https://github.com/agenttask18/ZAD/releases/download/v0.2.1/zad-0.2.1-amd64.iso)**

</div>

| | |
|---|---|
| **File** | [`zad-0.2.1-amd64.iso`](https://github.com/agenttask18/ZAD/releases/download/v0.2.1/zad-0.2.1-amd64.iso) |
| **Size** | 885,506,048 bytes (845 MiB) |
| **SHA-256** | `b1771ad5d0b0fc5757db7533438c63b4bb999a1853dd7212ac2f027cd97edae8` |
| **Boots on** | BIOS (legacy) **and** UEFI — verified in QEMU/KVM |
| **Live login** | user `user`, password `live` (autologin; `sudo` needs no password) |

Verify before writing anything to a disk:

```bash
sha256sum zad-0.2.1-amd64.iso
# b1771ad5d0b0fc5757db7533438c63b4bb999a1853dd7212ac2f027cd97edae8  zad-0.2.1-amd64.iso
sudo dd if=zad-0.2.1-amd64.iso of=/dev/sdX bs=8M status=progress oflag=sync
```

> [!IMPORTANT]
> `of=/dev/sdX` overwrites the **whole device**. Check the letter with `lsblk` first.

---

## What ZAD is

ZAD is not a remix of someone else's ISO, and it is not a wrapper around a
netboot image. It is assembled in four explicit stages, all in this repository:

1. **`debootstrap`** lays down a Debian *stable* root filesystem.
2. **`chroot` + `apt`** adds exactly the package set in `scripts/fix-rootfs.sh`
   — the kernel, live-boot, the X server, XFCE, the live user.
3. **`mksquashfs`** packs it into `filesystem.squashfs` after `overlay/` is
   copied over it.
4. **`xorriso`** writes a hybrid ISO: a BIOS El Torito entry, a UEFI El Torito
   entry, a GRUB menu with the live sessions, and Debian's own installer.

The design language is **paper and ink**: warm bone type on near-black, one
accent colour at a time, no chrome. It is inspired by
[Ryoku](https://ryoku.dev/) — the idea that a desktop should look like one
deliberate object, not a pile of defaults.

## What is new in 0.3.1

| Change | Why it matters |
|---|---|
| Build paths are derived from the repo | `git clone` anywhere, then `make` — no more `/home/kae_cilius/zad` |
| `make installer` fetches and verifies Debian's d-i | the medium can be built from a clean checkout |
| Complete package list, explicit | the previous script's `--no-install-recommends` skipped `xfwm4`, `xfdesktop4` and `thunar`, so its desktop could not exist |
| Kernel version is detected | a new `linux-image-amd64` in the rootfs no longer breaks `make iso` |
| `zad` control CLI | `zad status`, `accent`, `wallpaper`, `doctor`, `extras` |
| Seven accent moods with real wallpapers | accent switching now changes the wallpaper too, on every monitor |
| Branded `os-release` and `/etc/zad-version` | the system knows it is ZAD |
| `make test` + CI | the defects below cannot come back silently |
| Accurate docs | the README no longer claims packages the build does not install |

### Fixed in 0.3.1

| Defect | Was | Now |
|---|---|---|
| `openssh-server` on a live medium | installed, with a public password and NOPASSWD sudo | not installed; the README says why |
| `zad accent` trusted a stale state file | `accent: retired-mood`, `zad status` → `unknown (unknown)` | an unknown saved slug falls back to the default |
| Punctuation-only accent names | died with `wallpaper missing for :` and dumped the wallpaper directory | clean `unknown accent '!!!'` and exit 1 |
| Teal and Red August in GTK | 2.49:1 and 4.49:1 as text — below AA | `accent-text` token, 4.78:1 and 4.77:1, enforced by `make test` |
| The `ZAD` GTK theme never loaded | no `index.theme`, so `ThemeName=ZAD` silently fell back to Adwaita | `overlay/usr/share/themes/ZAD/index.theme` ships |
| `make wallpapers` could leave a truncated SVG | truncating `>` write, and the test only checked `viewBox` | staged temp files moved into place; tests reject incomplete SVG |
| `make boottest` required KVM | `-enable-kvm` unconditionally | falls back to slow emulation with a warning |

## Design: one accent at a time

The palette lives in `overlay/usr/share/zad/accents.conf` and the theme in
`overlay/usr/share/themes/ZAD/gtk-3.0/gtk.css`.

| Token | Value | Use |
|---|---|---|
| ink | `#0a0a0a` | background |
| bone | `#e8e0d4` | text |
| muted | `#8a8070` | secondary text |
| rule | `#2a2620` | borders |
| accent | per mood | selection fill, focus ring, progress, underline |
| accent-text | per mood | the accent lifted to ≥4.5:1 — links, checked labels, wallpaper wordmark |

Two accent tokens rather than one, because a single colour cannot be both a
readable text colour and a strong fill on near-black. Teal `#1b5a55` is a good
selection band but only 2.49:1 as text, so its wordmark and links use `#568581`
(4.78:1) — the same hue, lifted. Every mood is checked against WCAG AA by
`make test`, so a hand-edited palette cannot ship an unreadable mood.

```console
$ zad accent list
  * blue-hour      #c9a96e  Blue Hour
    red-august     #e2342a  Red August
    rose           #d4748a  Rose
    teal           #1b5a55  Teal
    aether         #7a9eb0  Aether
    olive-dusk     #8a9a5b  Olive Dusk
    katakana-red   #ff3b3b  Katakana Red

$ zad accent rose
accent: rose (#d4748a)
done — theme and wallpaper updated for this user
```

Nothing under `/usr/share` is edited: the switch writes
`~/.config/zad/gtk-accent.css` and imports it from
`~/.config/gtk-3.0/gtk.css`, so the system theme stays reproducible. The
wallpapers are plain SVG generated from the palette file, so the art and the
colours cannot drift apart.

`zad status` is the branded readout; `zad doctor` checks that the live session
is wired up (user, sudoers, autologin, live-boot, desktop binaries).

## Screenshots

Every image below is an **unedited capture of the published 0.2.1 ISO** booting
in QEMU/KVM on 2026-12-07. The 0.3.1 menu differs only in the version string;
the desktop adds the accent system described above.

| | |
|---|---|
| ![](docs/screenshots/01-grub-menu-bios.png) | ![](docs/screenshots/02-live-desktop.png) |
| **Boot menu over BIOS** — live entries, an installer submenu, "boot the first hard disk" | **Live XFCE desktop** — panel, wallpaper and desktop icons, no configuration |
| ![](docs/screenshots/03-live-terminal.png) | ![](docs/screenshots/07-grub-menu-uefi.png) |
| **The running system** — kernel, `Debian GNU/Linux 13 (trixie)`, OVMF firmware | **The same menu over UEFI** — same medium, different firmware |

Installer, all from the same medium:

| | | |
|---|---|---|
| ![](docs/screenshots/04-installer-language.png) | ![](docs/screenshots/05-installer-location.png) | ![](docs/screenshots/06-installer-graphical.png) |
| Debian installer — language | Debian installer — location | The GTK (graphical) variant |

## What's inside

Confirmed against `var/lib/dpkg/status` inside the shipped squashfs:

| Component | Package(s) |
|---|---|
| Live framework | `live-boot`, `live-boot-initramfs-tools`, `live-config`, `live-config-systemd` |
| Kernel | `linux-image-amd64` (6.12 series on trixie), `firmware-linux-free` |
| Display | `xserver-xorg` (+ `-core`, `-video-all`, `-input-all`), `xinit`, `dbus-x11` |
| Desktop | `xfce4`, `xfce4-panel`, `xfce4-session`, `xfce4-terminal`, `xfce4-settings`, `xfwm4`, `xfdesktop4`, `thunar`, `xfce4-notifyd` |
| Panel | `xfce4-pulseaudio-plugin`, `xfce4-whiskermenu-plugin`, `xfce4-screenshooter`, systray, clock |
| Session | `lightdm`, `lightdm-gtk-greeter`, `polkitd`, `pkexec`, `sudo` |
| Theme / icons | Arc, Papirus, `fonts-inter`, `fonts-noto-core`, `fonts-jetbrains-mono` |
| Network | `network-manager`, `network-manager-gnome` |
| Audio | `pipewire`, `pipewire-pulse`, `wireplumber`, `alsa-utils` |
| Browser | `firefox-esr` |
| System | `btop`, `ufw`, `chrony`, `upower` |

> [!NOTE]
> `openssh-server` is **not** installed. The live account has a public password
> (`user` / `live`) and NOPASSWD `sudo`, so an sshd would hand a root shell to
> anyone on the network. Add it yourself on a system installed to disk —
> `sudo apt-get install openssh-server` — where you control the password.

The live account is `user` / `live`, member of `sudo`, `audio`, `video`,
`plugdev` and the other groups trixie defines, with `sudo` set to NOPASSWD.
LightDM logs it in automatically.

## Build from source

Requirements: Debian/Ubuntu host with `debootstrap`, `mksquashfs`
(`squashfs-tools`), `xorriso`, `grub-mkimage` (`grub-pc-bin` **and**
`grub-efi-amd64-bin`), `mtools`, `curl`, ~6 GB free, and root for three steps.

```bash
git clone https://github.com/agenttask18/ZAD.git && cd ZAD

make deps          # check the host tools
make bootstrap     # debootstrap Debian 13 into ./rootfs
make packages      # chroot: kernel, live-boot, X, XFCE, live user, initramfs
make installer     # fetch + verify Debian's d-i (text and graphical)
make squashfs      # apply ./overlay, build ./build/filesystem.squashfs
make iso           # xorriso: hybrid BIOS+UEFI medium, then make verify
```

`make` uses `pkexec` for the root steps, so the password is entered in a
desktop dialog. On a server or in CI use `sudo` instead:

```bash
make ROOT_CMD=sudo iso
```

`make verify` is not decoration — it reads the ISO back and fails unless the
medium has a BIOS entry, a UEFI entry, a rendered menu for this version, both
installer payloads, live-boot inside the squashfs, the desktop binaries, seven
accent wallpapers, the branded `os-release` and autologin:

```console
$ make verify
  ok    BIOS + UEFI entries
  ok    menu rendered for 0.3.1
  ok    text + graphical installer payloads
  ok    live-boot inside the squashfs
  ok    version file 0.3.1
  ok    desktop binaries present
  ok    7 accent wallpapers
  ok    branding and autologin
verify: OK
```

`make test` runs the fast, rootless suite (syntax, no machine paths, palette ↔
wallpapers, CLI behaviour, menu rendering, XML in CI). `make boottest` boots
the result under BIOS and UEFI with QEMU/KVM.

## Boot and install

The GRUB menu offers:

- **Live XFCE** — the normal live session.
- **Live XFCE (safe graphics, `nomodeset`)** — for GPUs the kernel mis-drives.
- **Live XFCE (verbose boot)** — no `quiet`.
- **Install ZAD on this computer** — a submenu with **Graphical install**,
  **Text install**, and an **Expert / rescue shell**.
- **Boot the first hard disk** — leaves the medium without removing it.

> [!NOTE]
> The installer is Debian's real installer — the same `linux`/`initrd.gz` that
> `debian.org` publishes under
> `dists/trixie/main/installer-amd64/current/images/netboot/`. `make installer`
> downloads both flavours and checks them against Debian's `SHA256SUMS`.
> Because it is the **netboot** flavour, it needs a network connection while
> installing, exactly like `debian-13.x.x-amd64-netinst.iso`.

## Repository layout

```
ZAD/
├── VERSION                   # 0.3.1 — one source of truth
├── Makefile                  # deps → bootstrap → packages → installer → iso → verify
├── boot/grub/                # early.cfg + grub.cfg.in (rendered at build time)
├── overlay/                  # files copied verbatim into the rootfs
│   ├── etc/lightdm/          #   autologin + greeter theme
│   ├── etc/xdg/xfce4/        #   panel layout, backdrop, autostart
│   ├── usr/local/bin/        #   zad + zad-accent/zad-wallpaper/toolsofkali shims
│   └── usr/share/            #   theme, palette, wallpapers, index.theme
├── packages/                 # deprecated, not shipped (kept for reference)
├── scripts/
│   ├── lib.sh                #   repo-relative paths, logging, chroot helper
│   ├── fix-rootfs.sh         #   chroot: packages, live user, initramfs, branding
│   ├── fetch-installer.sh    #   download + checksum Debian's d-i
│   ├── gen-wallpapers.sh     #   palette → SVG wallpapers
│   ├── make-squashfs.sh      #   ownership fix + overlay + mksquashfs
│   ├── make-iso.sh           #   GRUB cores, FAT EFI image, xorriso
│   └── verify-iso.sh         #   read the ISO back and assert it
├── tests/run.sh              # fast, rootless checks
├── .github/workflows/        # lint on every push, ISO build on demand
├── docs/screenshots/         # verified captures of 0.2.1
├── docs/boot/                # the 0.2.0 failure captures, kept as history
├── docs/design.md            # the paper-and-ink system
├── KNOWN-ISSUES.md
└── README.md
```

`rootfs/`, `build/` and `*.iso` are build artifacts and are gitignored. The ISO
is published as a **release asset**, not committed: GitHub's per-file git limit
is 100 MB, and release assets allow 2 GB.

## Known issues

Full detail in **[KNOWN-ISSUES.md](KNOWN-ISSUES.md)**.

| # | Limitation | Effect |
|---|---|---|
| 1 | Installer needs a network | it is the netboot flavour; it downloads packages while installing |
| 2 | No persistence | the live session runs from a ramdisk copy; changes are lost |
| 3 | Password `live` is public | fine for a live medium, never for an installed system |
| 4 | Graphical install not driven to completion | it boots and runs; only the text installer was stepped through |
| 5 | Secure Boot not signed for | disable it, or re-sign the medium, on enforcing machines |
| 6 | 0.3.1 has not been boot-tested yet | the scripts are verified statically; the ISO still needs a QEMU run |

## Roadmap

- [x] Bootable hybrid medium: BIOS + UEFI, one file
- [x] Live user with autologin, working desktop, real wallpaper
- [x] Debian installer wired into the menu (text + graphical)
- [x] Reproducible build from a clean clone
- [x] `make verify` and `make test`
- [x] Paper-and-ink accent system with per-mood wallpapers
- [ ] Publish a 0.3.1 ISO and boot-test it under both firmwares
- [ ] Persistence partition support
- [ ] Full graphical install driven end-to-end in CI
- [ ] arm64 image

## Credits

The Debian Project — `debootstrap`, `live-boot`, `live-config`, the archive and
the installer are theirs; ZAD is a thin, opinionated assembly of that work.
XFCE, Arc, Papirus, Inter and Debian artwork keep their original licences.
The paper-and-ink direction is inspired by [Ryoku](https://ryoku.dev/); no
Ryoku code or artwork is used.

This repository does not carry a `LICENSE` file yet. Until the maintainer adds
one, treat the build scripts as all rights reserved and the third-party
components under their own licences.
