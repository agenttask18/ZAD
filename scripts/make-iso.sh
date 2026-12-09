#!/bin/bash
# Assemble the ZAD hybrid ISO with xorriso (the recipe Debian live-build uses):
#   BIOS  <- El Torito, GRUB i386-pc eltorito.img + hybrid MBR
#   UEFI  <- El Torito EFI boot image (FAT) with BOOTX64.EFI
#   live  <- /live/{vmlinuz,initrd.img,filesystem.squashfs}
#   inst  <- /install (text d-i) and /install/gtk (graphical d-i)
#
# Nothing here is machine-specific: paths come from scripts/lib.sh, the kernel
# version is read from the rootfs, and the menu is rendered from grub.cfg.in.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_repo

for tool in xorriso grub-mkimage mformat mcopy mmd mdir unsquashfs sha256sum; do
    command -v "$tool" >/dev/null || die "missing host tool: $tool (run: make deps)"
done

GRUB_PC=/usr/lib/grub/i386-pc
[ -d "$GRUB_PC" ] || die "missing $GRUB_PC (install grub-pc-bin)"
EFI=/usr/lib/grub/x86_64-efi
[ -d "$EFI" ] || die "missing $EFI (install grub-efi-amd64-bin)"

KVER="$(rootfs_kernel_version)"
[ -n "$KVER" ] || die "no kernel in $ROOTFS/boot (run: make packages)"
[ -f "$ROOTFS/boot/vmlinuz-$KVER" ] || die "missing $ROOTFS/boot/vmlinuz-$KVER"
[ -f "$ROOTFS/boot/initrd.img-$KVER" ] || die "missing $ROOTFS/boot/initrd.img-$KVER"
[ -s "$SQUASH" ] || die "no $SQUASH (run: make squashfs)"

for f in "$INSTALLER/text/initrd.gz" "$INSTALLER/gtk/initrd.gz" \
         "$INSTALLER/text/linux" "$INSTALLER/gtk/linux"; do
    [ -s "$f" ] || die "missing installer payload: $f (run: make installer)"
done

log "rendering the boot menu (ZAD $VERSION)"
sed "s|@VERSION@|$VERSION|g" "$REPO/boot/grub/grub.cfg.in" > "$BUILD/grub.cfg"
! grep -q '@VERSION@' "$BUILD/grub.cfg" || die "unrendered placeholder in grub.cfg"

log "ISO tree"
rm -rf "$ISODIR"
mkdir -p "$ISODIR"/live "$ISODIR"/install/gtk "$ISODIR"/boot/grub/fonts
install -m 0644 "$ROOTFS/boot/vmlinuz-$KVER"      "$ISODIR/live/vmlinuz"
install -m 0644 "$ROOTFS/boot/initrd.img-$KVER"   "$ISODIR/live/initrd.img"
cp "$SQUASH" "$ISODIR/live/filesystem.squashfs"
install -m 0644 "$INSTALLER/text/linux"     "$ISODIR/install/vmlinuz"
install -m 0644 "$INSTALLER/text/initrd.gz" "$ISODIR/install/initrd.gz"
install -m 0644 "$INSTALLER/gtk/linux"      "$ISODIR/install/gtk/vmlinuz"
install -m 0644 "$INSTALLER/gtk/initrd.gz"  "$ISODIR/install/gtk/initrd.gz"
install -m 0644 "$BUILD/grub.cfg"           "$ISODIR/boot/grub/grub.cfg"
printf 'ZAD %s — Zero-Age Debian / XFCE (amd64)\nhttps://github.com/agenttask18/ZAD\n' \
    "$VERSION" > "$ISODIR/README.txt"

log "GRUB module trees (runtime, read from the medium)"
cp -a "$GRUB_PC" "$ISODIR/boot/grub/i386-pc"
cp -a "$EFI"     "$ISODIR/boot/grub/x86_64-efi"
find "$ISODIR/boot/grub" -name modinfo.sh -delete
if [ -f /usr/share/grub/unicode.pf2 ]; then
    cp /usr/share/grub/unicode.pf2 "$ISODIR/boot/grub/fonts/"
else
    warn "no /usr/share/grub/unicode.pf2; the menu will stay in text mode"
fi

log "early config embedded in both core images"
install -m 0644 "$REPO/boot/grub/early.cfg" "$BUILD/early.cfg"

BIOS_MODS="biosdisk part_msdos part_gpt fat iso9660 normal linux echo search search_fs_file search_label configfile test sleep true boot cat ls all_video gfxterm font png video serial terminal"
EFI_MODS="part_msdos part_gpt fat iso9660 normal linux echo search search_fs_file search_label configfile test sleep true boot cat ls all_video gfxterm font png video efi_gop efi_uga serial terminal"

log "BIOS core: cdboot.img + i386-pc core.img -> eltorito.img"
rm -f "$BUILD/core.img" "$BUILD/eltorito.img"
grub-mkimage -O i386-pc -o "$BUILD/core.img" -d "$GRUB_PC" -p /boot/grub \
    -c "$BUILD/early.cfg" $BIOS_MODS
cat "$GRUB_PC/cdboot.img" "$BUILD/core.img" > "$BUILD/eltorito.img"
install -m 0644 "$BUILD/eltorito.img" "$ISODIR/boot/grub/i386-pc/eltorito.img"
ls -l "$BUILD/eltorito.img"

log "UEFI core: BOOTX64.EFI + FAT image"
rm -f "$BUILD/BOOTX64.EFI" "$BUILD/efi.img"
grub-mkimage -O x86_64-efi -o "$BUILD/BOOTX64.EFI" -d "$EFI" -p /boot/grub \
    -c "$BUILD/early.cfg" $EFI_MODS
ls -l "$BUILD/BOOTX64.EFI"
# No -F here on purpose. -F forces FAT32, and FAT32 has a minimum size of
# ~32 MB; an 8 MB FAT32 volume is invalid and EDK2's FAT driver refuses to
# mount it, so the firmware silently skipped the medium and dropped to its
# shell. Letting mformat choose gives FAT12 at this size, which is what Debian
# ships in its own efi.img.
mformat -i "$BUILD/efi.img" -C -T 16384 -v ZAD ::
mmd -i "$BUILD/efi.img" ::/EFI ::/EFI/BOOT ::/boot ::/boot/grub
mcopy -i "$BUILD/efi.img" "$BUILD/BOOTX64.EFI"     ::/EFI/BOOT/BOOTX64.EFI
mcopy -i "$BUILD/efi.img" "$BUILD/grub.cfg"        ::/boot/grub/grub.cfg
install -m 0644 "$BUILD/efi.img" "$ISODIR/boot/grub/efi.img"
mdir -i "$BUILD/efi.img" ::/EFI/BOOT | tail -3

log "tree sizes"
du -sh "$ISODIR"/* | sort -h

log "xorriso: hybrid BIOS + UEFI"
rm -f "$ISO"
xorriso -as mkisofs \
    -r -J -l -cache-inodes -iso-level 3 \
    -V "ZAD" \
    -publisher "https://github.com/agenttask18/ZAD" \
    -b /boot/grub/i386-pc/eltorito.img \
    -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info \
    --grub2-mbr "$GRUB_PC/boot_hybrid.img" \
    -eltorito-alt-boot -e /boot/grub/efi.img -no-emul-boot \
    -isohybrid-gpt-basdat -isohybrid-apm-hfsplus \
    -o "$ISO" "$ISODIR" 2>&1 | tail -8

log "RESULT"
ls -lh "$ISO"
( cd "$REPO" && sha256sum "$(basename "$ISO")" | tee "$(basename "$ISO").sha256" )
df -B1 "$BUILD" | tail -1 | awk '{printf "    free:    %.2f GiB\n", $4/1073741824}'
