# Boot evidence — how each capture was made

> **Historical: this directory documents 0.2.0, the release that did not boot.**
> Those defects are fixed in 0.2.1 — see [`docs/screenshots/`](../screenshots/)
> for the same checks passing, and [`KNOWN-ISSUES.md`](../../KNOWN-ISSUES.md)
> for each fix. Nothing here was retouched.

Every image in this directory is an **unedited screenshot of a real virtual
machine booting the published `zad-0.2.0-amd64.iso`** (or its root filesystem),
taken on 2026-12-07 on a Debian host with QEMU/KVM. Nothing here is a mock-up,
a render, or a screenshot of another distribution.

| File | Firmware / setup | Reproduce with |
|---|---|---|
| `01-bios-no-bootable-device.png` | Legacy BIOS (SeaBIOS), ISO attached as CD-ROM | `qemu-system-x86_64 -enable-kvm -m 512 -cdrom zad-0.2.0-amd64.iso -boot d` |
| `02-uefi-grub-prompt.png` | UEFI (OVMF), ISO attached as CD-ROM | `qemu-system-x86_64 -enable-kvm -m 1200 -bios /usr/share/OVMF/OVMF.fd -cdrom zad-0.2.0-amd64.iso -boot d` |
| `03-kernel-panic-live-scripts-missing.png` | UEFI, GRUB prompt, kernel and initrd loaded by hand from the ISO | at the `grub>` prompt: `set root=(cd0)` / `linux /boot/vmlinuz boot=live components quiet splash` / `initrd /boot/initrd.img` / `boot` |
| `04-boots-to-text-login.png` | UEFI-less direct kernel boot of the ISO's `vmlinuz` with a **minimal replacement initramfs** that mounts the ISO's own `filesystem.squashfs` through overlayfs | see below |
| `05-userspace-shell-ok.png` | same machine as `04`, logged in at tty1 | — |

## About `04` and `05`

These two are deliberately *not* a claim that the ISO boots. They answer a
different question: **is the root filesystem inside the ISO sound?** To find out,
the ISO's `/boot/vmlinuz` and `/live/filesystem.squashfs` were used unmodified,
with a hand-built initramfs (busybox + `squashfs.ko` + `overlay.ko` from the
ISO's own module tree) that mounts the squashfs read-only and layers a tmpfs
overlay on top — the same technique Debian's live-boot uses.

Result: systemd 257 starts, reaches `graphical.target`, and `lightdm.service`
fails because no X server is installed. The capture shows the text login and a
working shell, i.e. **the userspace is healthy and the boot chain is not**.

Capture mechanics: QEMU ran headless (`-display none -monitor unix:...`), the
guest screen was grabbed with the HMP `screendump` command at 1280×800
(720×400 for the plain BIOS text screen), and keyboard input was sent with
`sendkey`. No image was cropped, retouched, or annotated.

## Why there are no desktop screenshots

Because there is no desktop to photograph: `xserver-xorg` and `xinit` are not in
the image's 502 packages, so neither LightDM nor `startx` can start. A desktop
screenshot will be added to the README in the first release that actually
reaches one — see [KNOWN-ISSUES.md](../../KNOWN-ISSUES.md).
