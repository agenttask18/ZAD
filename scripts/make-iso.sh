#!/bin/bash
# Assemble the ZAD hybrid ISO with xorriso (the recipe Debian live-build uses):
#   BIOS  <- El Torito, GRUB i386-pc eltorito.img + hybrid MBR
#   UEFI  <- El Torito EFI boot image (FAT) with BOOTX64.EFI
#   live  <- /live/{vmlinuz,initrd.img,filesystem.squashfs}
#   inst  <- /install (text d-i) and /install/gtk (graphical d-i)
set -euo pipefail
REPO=/home/kae_cilius/zad
BUILD=/tmp/zadbuild
ISODIR=$BUILD/isoroot
PC=$BUILD/grubpc/usr/lib/grub/i386-pc
EFI=/usr/lib/grub/x86_64-efi
SQUASH=$REPO/build/filesystem.squashfs
OUT=$REPO/zad-0.2.1-amd64.iso
KVER=6.12.117+deb13-amd64
log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

for f in "$SQUASH" "$BUILD/di/text/initrd.gz" "$BUILD/di/gtk/initrd.gz" "$PC/boot_hybrid.img" "$PC/cdboot.img"; do
    [ -s "$f" ] || { echo "missing/short: $f"; exit 1; }
done

log "ISO tree"
rm -rf "$ISODIR"
mkdir -p "$ISODIR"/live "$ISODIR"/install/gtk "$ISODIR"/boot/grub/fonts
install -m 0644 "$REPO/rootfs/boot/vmlinuz-$KVER" "$ISODIR/live/vmlinuz"
install -m 0644 "$REPO/rootfs/boot/initrd.img-$KVER" "$ISODIR/live/initrd.img"
cp "$SQUASH" "$ISODIR/live/filesystem.squashfs"
install -m 0644 "$BUILD/di/text/linux"    "$ISODIR/install/vmlinuz"
install -m 0644 "$BUILD/di/text/initrd.gz" "$ISODIR/install/initrd.gz"
install -m 0644 "$BUILD/di/gtk/linux"     "$ISODIR/install/gtk/vmlinuz"
install -m 0644 "$BUILD/di/gtk/initrd.gz" "$ISODIR/install/gtk/initrd.gz"
install -m 0644 "$REPO/boot/grub/grub.cfg"  "$ISODIR/boot/grub/grub.cfg"
printf 'ZAD 0.2.1 — Zero-Age Debian / XFCE (amd64)\nhttps://github.com/agenttask18/ZAD\n' > "$ISODIR/README.txt"

log "GRUB module trees (runtime, read from the medium)"
cp -a "$PC"  "$ISODIR/boot/grub/i386-pc"
cp -a "$EFI" "$ISODIR/boot/grub/x86_64-efi"
[ -f /usr/share/grub/unicode.pf2 ] && cp /usr/share/grub/unicode.pf2 "$ISODIR/boot/grub/fonts/" || true
rm -f "$ISODIR"/boot/grub/*/modinfo.sh

log "early config embedded in both core images"
install -m 0644 "$REPO/boot/grub/early.cfg" "$BUILD/early.cfg"

BIOS_MODS="biosdisk part_msdos part_gpt fat iso9660 normal linux echo search search_fs_file search_label configfile test sleep true boot cat ls all_video gfxterm font png video serial terminal"
EFI_MODS="part_msdos part_gpt fat iso9660 normal linux echo search search_fs_file search_label configfile test sleep true boot cat ls all_video gfxterm font png video efi_gop efi_uga serial terminal"

log "BIOS core: cdboot.img + i386-pc core.img -> eltorito.img"
rm -f "$BUILD/core.img" "$BUILD/eltorito.img"
grub-mkimage -O i386-pc -o "$BUILD/core.img" -d "$PC" -p /boot/grub -c "$BUILD/early.cfg" $BIOS_MODS
ls -l "$BUILD/core.img"
cat "$PC/cdboot.img" "$BUILD/core.img" > "$BUILD/eltorito.img"
install -m 0644 "$BUILD/eltorito.img" "$ISODIR/boot/grub/i386-pc/eltorito.img"
ls -l "$BUILD/eltorito.img"

log "UEFI core: BOOTX64.EFI + FAT image"
rm -f "$BUILD/BOOTX64.EFI" "$BUILD/efi.img"
grub-mkimage -O x86_64-efi -o "$BUILD/BOOTX64.EFI" -d "$EFI" -p /boot/grub -c "$BUILD/early.cfg" $EFI_MODS
ls -l "$BUILD/BOOTX64.EFI"
# No -F here on purpose. -F forces FAT32, and FAT32 has a minimum size of
# ~32 MB; an 8 MB FAT32 volume is invalid and EDK2's FAT driver refuses to
# mount it, so the firmware silently skipped the medium and dropped to its
# shell. Letting mformat choose gives FAT12 at this size, which is what Debian
# ships in its own efi.img.
mformat -i "$BUILD/efi.img" -C -T 16384 -v ZAD ::
# The same grub.cfg as on the ISO: GRUB starts with $root pointing at this FAT
# image (it is what the firmware loaded), so `normal` needs a config here.
mmd -i "$BUILD/efi.img" ::/EFI ::/EFI/BOOT ::/boot ::/boot/grub
mcopy -i "$BUILD/efi.img" "$BUILD/BOOTX64.EFI"             ::/EFI/BOOT/BOOTX64.EFI
mcopy -i "$BUILD/efi.img" "$REPO/boot/grub/grub.cfg"       ::/boot/grub/grub.cfg
install -m 0644 "$BUILD/efi.img" "$ISODIR/boot/grub/efi.img"
mdir -i "$BUILD/efi.img" ::/EFI/BOOT | tail -3
ls -l "$BUILD/efi.img"

log "tree sizes"
du -sh "$ISODIR"/* | sort -h

log "xorriso: hybrid BIOS + UEFI"
rm -f "$OUT"
xorriso -as mkisofs \
    -r -J -l -cache-inodes -iso-level 3 \
    -V "ZAD" \
    -publisher "https://github.com/agenttask18/ZAD" \
    -b /boot/grub/i386-pc/eltorito.img \
    -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info \
    --grub2-mbr "$PC/boot_hybrid.img" \
    -eltorito-alt-boot -e /boot/grub/efi.img -no-emul-boot \
    -isohybrid-gpt-basdat -isohybrid-apm-hfsplus \
    -o "$OUT" "$ISODIR" 2>&1 | tail -8

log "RESULT"
ls -lh "$OUT"
( cd "$REPO" && sha256sum "$(basename "$OUT")" | tee "$(basename "$OUT").sha256" )
df -B1 / | tail -1 | awk '{printf "free after ISO: %.2f GiB\n", $4/1073741824}'
