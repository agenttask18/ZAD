#!/bin/bash
# Apply the ZAD overlay and pack the rootfs into filesystem.squashfs.
#
# The kernel and initramfs are deliberately left out of the squashfs: the medium
# boots them from /live, so keeping a second copy inside the image only adds
# ~50 MiB. Modules stay, of course — the live system needs /lib/modules.
#
# Run through `make squashfs`, or as root:  sudo scripts/make-squashfs.sh
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root
require_repo

[ -d "$ROOTFS/etc" ] || die "no rootfs at $ROOTFS (run: make bootstrap && make packages)"
[ -f "$ROOTFS/usr/lib/os-release" ] || die "no /usr/lib/os-release in the rootfs (run: make packages)"

log "normalising ownership of /etc and /usr (a cp -a by uid 1000 causes this)"
chown root:root "$ROOTFS/etc" "$ROOTFS/usr"
find "$ROOTFS/etc" "$ROOTFS/usr" -uid 1000 -exec chown root:root {} + 2>/dev/null || true
chmod 0755 "$ROOTFS/etc/polkit-1" "$ROOTFS/etc/polkit-1/rules.d" 2>/dev/null || true

log "applying overlay"
cp -a "$REPO/overlay/." "$ROOTFS"/
chown root:root "$ROOTFS/etc" "$ROOTFS/usr" 2>/dev/null || true
find "$ROOTFS/etc" "$ROOTFS/usr" -uid 1000 -exec chown root:root {} + 2>/dev/null || true
chown -R root:root "$ROOTFS/etc/skel" "$ROOTFS/etc/xdg" 2>/dev/null || true
chown -R 1000:1000 "$ROOTFS/home/user"

log "version and branding"
printf '%s\n' "$VERSION" > "$ROOTFS/etc/zad-version"
sed -i \
    -e "s|^PRETTY_NAME=.*|PRETTY_NAME=\"ZAD $VERSION (Zero-Age Debian)\"|" \
    -e "s|^VERSION_ID=.*|VERSION_ID=\"$VERSION\"|" \
    -e "s|^VERSION=.*|VERSION=\"$VERSION (trixie)\"|" \
    -e "s|^ZAD_VERSION=.*|ZAD_VERSION=\"$VERSION\"|" \
    "$ROOTFS/usr/lib/os-release"

log "live-image hygiene"
: > "$ROOTFS/etc/fstab"
: > "$ROOTFS/etc/machine-id"
rm -f "$ROOTFS/etc/resolv.conf"
rm -rf "$ROOTFS"/var/lib/apt/lists/* "$ROOTFS"/var/cache/apt/archives/*.deb
rm -rf "$ROOTFS"/tmp/* "$ROOTFS"/var/tmp/* "$ROOTFS/root/.bash_history" 2>/dev/null || true
chmod 1777 "$ROOTFS/tmp" "$ROOTFS/var/tmp"

log "sanity: autologin, sudoers, accent assets"
grep -q '^autologin-user=user$' "$ROOTFS/etc/lightdm/lightdm.conf" \
    || die "lightdm autologin is not configured"
test -f "$ROOTFS/etc/sudoers.d/90-zad-live" || die "sudoers rule missing"
test -x "$ROOTFS/usr/local/bin/zad" || die "zad CLI missing from the overlay"
missing=0
for f in "$ROOTFS"/usr/share/backgrounds/zad/*.svg; do
    [ -f "$f" ] || missing=$((missing + 1))
done
[ "$missing" -eq 0 ] || die "accent wallpapers missing (run: make wallpapers)"
stat -c '    %U:%G %a %n' "$ROOTFS/etc" "$ROOTFS/usr" "$ROOTFS/etc/passwd" \
    "$ROOTFS/etc/shadow" "$ROOTFS/etc/sudoers.d/90-zad-live"

log "building filesystem.squashfs (gzip, 128 KiB blocks)"
mkdir -p "$BUILD"
rm -f "$SQUASH"
mksquashfs "$ROOTFS" "$SQUASH" \
    -comp gzip -b 131072 -noappend -processors "$(nproc)" -mem "${MKSQUASHFS_MEM:-512M}" \
    -wildcards \
    -e "proc/*" "sys/*" "dev/*" "run/*" "tmp/*" "var/tmp/*" \
       "boot/vmlinuz-*" "boot/initrd.img-*" \
    -no-recovery 2>&1 | tail -12

log "RESULT"
ls -lh "$SQUASH"
printf '    files:   %s\n' "$(unsquashfs -l "$SQUASH" 2>/dev/null | wc -l)"
printf '    version: %s\n' "$(unsquashfs -cat "$SQUASH" etc/zad-version 2>/dev/null | head -1)"
printf '    zad:     %s\n' "$(unsquashfs -ll "$SQUASH" usr/local/bin/zad 2>/dev/null | awk '{print $1, $2, $3}')"
df -B1 "$BUILD" | tail -1 | awk '{printf "    free:    %.2f GiB\n", $4/1073741824}'
