# Known issues — ZAD 0.3.1

> **Short version: 0.3.1 has not been booted yet.** It is the release that makes
> the build reproducible and the accent system readable; the last boot-tested
> medium is 0.2.1. Everything the scripts promise is checked by `make test` and
> `make verify`, but an ISO still has to be built and booted under BIOS and UEFI
> before this file can call 0.3.1 released.

Boot evidence for 0.2.1 lives in [`docs/screenshots/`](docs/screenshots/); the
0.2.0 failure captures are kept in [`docs/boot/`](docs/boot/) as history.

---

## Fixed in 0.3.1

### 1. `openssh-server` on a live medium

The package list installed `openssh-server`, and the live account is `user` /
`live` with NOPASSWD `sudo`. Any machine that reached the network handed a root
shell to anyone who could reach port 22. It is no longer installed. The README
explains how to add it on an installed system, where the password is yours.

### 2. The saved accent was trusted blindly

`zad accent` read `~/.config/zad/accent` and passed the slug straight on. If the
file named a profile that no longer existed, the query ran over every profile:
`zad accent` printed `accent: retired-mood` and `zad status` printed
`unknown (unknown)`. The guard existed but tested the exit status of a function
that always succeeded. It now checks that the query returned a row and falls
back to the default profile.

### 3. A punctuation-only accent name dumped the wallpaper directory

`zad accent '!!!'` slugified to the empty string, which the query reads as "all
profiles". The command printed the matching wallpaper directory and then died on
`zad: wallpaper missing for :`. An empty slug after slugifying is now rejected
with `unknown accent '!!!'` and exit 1.

### 4. Teal and Red August were unreadable as text

The accent was used for links, checked labels and the wallpaper wordmark, but a
strong fill is not a text colour. Measured against `#0a0a0a`: Teal `#1b5a55` was
2.49:1 and Red August `#e2342a` was 4.49:1, both below WCAG AA. Bone text on any
accent was worse (1.7–2.7:1), so selection now uses ink on the accent fill. Each
profile gained an `accent-text` field (`#568581` = 4.78:1, `#e43f35` = 4.77:1 for
those two). Both `scripts/gen-wallpapers.sh` and `tests/run.sh` enforce the
4.5:1 floor, so a hand-edited palette cannot regress.

### 5. The `ZAD` GTK theme never loaded

`xsettings.xml` sets `Net/ThemeName=ZAD`, but the theme directory had no
`index.theme`. GTK did not find a theme by that name and fell back to Adwaita
while the custom CSS was applied around it. `overlay/usr/share/themes/ZAD/index.theme`
now ships.

### 6. `make wallpapers` could leave a truncated SVG

The generator wrote each file with a plain `>` redirect, and `make test` only
checked that `viewBox` appeared. A failed run could therefore leave a file that
looked present and rendered as nothing. Each SVG is now written to a staging
directory, checked for a closing `</svg>` and non-empty body, and moved into
place; the test rejects incomplete SVG and checks the complete document.

### 7. `make boottest` required KVM

The recipe passed `-enable-kvm` unconditionally, so it failed on any host without
`/dev/kvm`. It now detects a writable `/dev/kvm`, uses it when present, and warns
and continues in emulation when it is not.

---

## Fixed in 0.3.0

These were real defects in the repository, found by reading it, not by guessing.

### 1. The build only worked in one home directory

`fix-rootfs.sh`, `make-squashfs.sh` and `make-iso.sh` hard-coded
`/home/kae_cilius/zad`. `git clone` anywhere else, then `make bootstrap`,
produced a rootfs that `make packages` refused to find.

`scripts/lib.sh` now derives `REPO`, `ROOTFS`, `BUILD`, `ISO` and `VERSION`
from the script's own location. `tests/run.sh` fails if an absolute build path
comes back.

### 2. The installer payload had no source

`make-iso.sh` required `/tmp/zadbuild/di/{text,gtk}/…` but nothing in the
repository ever created it, so `make iso` failed on a clean checkout.

`make installer` runs `scripts/fetch-installer.sh`, which downloads Debian's
netboot `linux` and `initrd.gz` for both flavours, verifies each file against
the `SHA256SUMS` that Debian publishes for the same image set, and rejects
truncated downloads.

### 3. The package set could not produce the documented desktop

The old `fix-rootfs.sh` installed `xfce4-session`, `xfce4-panel` and
`xfce4-terminal` with `--no-install-recommends`. `xfwm4`, `xfdesktop4` and
`thunar` are *Recommends* of `xfce4-session`, so a clean build would have had no
window manager, no desktop icons and no wallpaper — while the README claimed
`xfce4`, `thunar`, `network-manager`, `pipewire`, `firefox-esr`, `btop`,
`openssh-server`, `ufw`, `chrony`, Arc and Papirus. The enclosed screenshots
show Firefox and desktop icons, so the published ISO was built from a larger
list than the one committed.

The list is now explicit and complete, and `make verify` checks
`firefox-esr`, `xfdesktop`, `xfwm4`, `thunar`, `lightdm` and the `zad` CLI
inside the squashfs.

### 4. A missing kernel

`debootstrap` does not install a kernel, and the old script did not either, yet
`make-iso.sh` pinned `KVER=6.12.117+deb13-amd64`. `linux-image-amd64` is now
installed, and the ISO script reads the version from the rootfs instead of
hard-coding it.

### 5. The accent never changed the wallpaper

`zad-accent` hard-coded `monitor0` and pointed at
`/usr/share/backgrounds/zad/*.jpg`, files that did not exist. It changed the GTK
colour and silently skipped the wallpaper — the same bug class that
`KNOWN-ISSUES.md` #8 claimed was fixed.

`zad accent` now:
- sets every `last-image` property xfconf exposes, with fallback nodes for the
  common monitor names;
- ships one SVG wallpaper per mood, generated from the palette file;
- writes a user-local CSS override and imports it, leaving `/usr/share` alone.

`make test` checks that all seven profiles have a wallpaper and that the
generated art matches the palette.

### 6. `toolsofkali` could break the system

The old script added the whole `kali-rolling` archive to a Debian stable image
with `apt-key` (removed in Debian 13/apt 3) to install ~10 GB of packages.
Mixing rolling Kali into trixie is a dependency-conflict generator.

The name now points at `zad extras security`, which installs a small
Debian-only set (`nmap`, `tcpdump`, `netcat-openbsd`, `dnsutils`, `whois`,
`lsof`, `strace`) and adds no third-party repositories.

### 7. The docs described code that did not exist

`KNOWN-ISSUES.md` said the embedded `early.cfg` probes `(cd)`, `(cd0)`, `(cd1)`
and `(hd0)`; it is two lines (`insmod normal`, `normal`) and the probing is the
`search` line in the menu. `packages/` was never copied into the image, and
`os-report` read an `/etc/zad-version` that nothing created. The version file is
now generated at build time and `zad status` replaces the script; the old
`packages/` tree is kept for reference only and is not shipped.

### 8. The wallpaper had a version label baked into the PNG

Both the PNG and the release name said 0.2.1. The SVG wallpapers carry no
version, so a release bump cannot leave a stale number on the desktop.

---

## Still open in 0.3.1

| # | Limitation | Detail |
|---|---|---|
| 1 | **No boot test yet** | 0.3.1 has been verified statically (`make test`, menu rendering, ISO verification logic) but no ISO has been built and booted in this environment. Build it and run `make boottest` before publishing. |
| 2 | **The installer needs a network** | ZAD ships Debian's *netboot* installer, not a full CD image. It fetches the package set from a mirror during install, exactly like `debian-13.x.x-amd64-netinst.iso`. |
| 3 | **No persistence** | The live session runs from a ramdisk copy; changes are lost at shutdown. |
| 4 | **Password `live` is public** | `user` has `sudo` NOPASSWD and the password is in the README. Intentional for a live medium, unacceptable on an installed system. |
| 5 | **GUI installer unverified end-to-end** | It boots to its first screen; only the text installer was stepped through past language and location. |
| 6 | **Secure Boot is not signed for** | The UEFI path boots under OVMF. On a machine enforcing Secure Boot, disable it or re-sign the medium. |
| 7 | **amd64 only** | No arm64 or i386 build. |
| 8 | **No LICENSE file** | A licence choice is the maintainer's call. Until then the scripts are not explicitly licensed. |
| 9 | **No SSH, by design** | `openssh-server` is deliberately absent; installing it on the live session re-creates the open-shell problem. Use it only on a disk install with a password you chose. |

---

## Reporting

Open an issue with the output of:

```bash
xorriso -indev zad-0.3.1-amd64.iso -report_el_torito plain
sha256sum zad-0.3.1-amd64.iso
make test
```

and, if it does not boot, a screenshot of the first screen that goes wrong plus
the QEMU command line you used.
