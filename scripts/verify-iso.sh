#!/bin/bash
# Assert that the built medium really is a ZAD medium.
#
# This is not decoration: every check here maps to a defect that shipped before
# (no BIOS entry, no menu, missing installer, missing live-boot). It reads the
# ISO back instead of trusting the build log.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_repo

[ -f "$ISO" ] || die "no $ISO (run: make iso)"

WORK="$(mktemp -d "$BUILD/verify.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; exit 1; }

log "El Torito boot records"
torito="$(xorriso -indev "$ISO" -report_el_torito plain 2>/dev/null)"
printf '%s\n' "$torito" | grep -E 'El Torito (boot img|img path)' | sed 's/^/    /'
printf '%s\n' "$torito" | grep -q 'BIOS' || fail "no BIOS boot record"
printf '%s\n' "$torito" | grep -q 'UEFI' || fail "no UEFI boot record"
pass "BIOS + UEFI entries"

log "boot menu and payload"
xorriso -osirrox on -indev "$ISO" \
    -extract /boot/grub/grub.cfg "$WORK/grub.cfg" >/dev/null 2>&1 \
    || fail "no /boot/grub/grub.cfg on the medium"
grep -q "ZAD $VERSION" "$WORK/grub.cfg" || fail "menu does not carry version $VERSION"
grep -q '/live/filesystem.squashfs' "$WORK/grub.cfg" || fail "menu does not search for the squashfs"
grep -q '@VERSION@' "$WORK/grub.cfg" && fail "unrendered placeholder in menu"
pass "menu rendered for $VERSION"

installer_count="$(xorriso -indev "$ISO" -find /install -name initrd.gz 2>/dev/null | grep -c 'initrd.gz' || true)"
[ "$installer_count" -eq 2 ] || fail "need text + graphical installer initrd (found $installer_count)"
pass "text + graphical installer payloads"

log "squashfs contents"
xorriso -osirrox on -indev "$ISO" \
    -extract /live/filesystem.squashfs "$WORK/filesystem.squashfs" >/dev/null 2>&1 \
    || fail "no /live/filesystem.squashfs"
unsquashfs -l "$WORK/filesystem.squashfs" 'usr/lib/live/boot/*' >/dev/null 2>&1 \
    || fail "live-boot missing from the squashfs"
pass "live-boot inside the squashfs"

got_version="$(unsquashfs -cat "$WORK/filesystem.squashfs" etc/zad-version 2>/dev/null | head -1)"
[ "$got_version" = "$VERSION" ] || fail "squashfs says version '${got_version:-none}', expected $VERSION"
pass "version file $VERSION"

for bin in usr/local/bin/zad usr/bin/xfce4-session usr/bin/xfdesktop usr/bin/xfwm4 \
           usr/bin/thunar usr/bin/firefox-esr usr/sbin/lightdm; do
    unsquashfs -ll "$WORK/filesystem.squashfs" "$bin" >/dev/null 2>&1 \
        || fail "missing /$bin in the squashfs"
done
pass "desktop binaries present"

svg_count="$(unsquashfs -l "$WORK/filesystem.squashfs" 'usr/share/backgrounds/zad/*.svg' 2>/dev/null | grep -c '\.svg$' || true)"
[ "$svg_count" -ge 7 ] || fail "accent wallpapers missing (found $svg_count)"
pass "$svg_count accent wallpapers"

unsquashfs -cat "$WORK/filesystem.squashfs" usr/lib/os-release 2>/dev/null | grep -q '^NAME="ZAD"' \
    || fail "os-release is not branded"
unsquashfs -cat "$WORK/filesystem.squashfs" etc/lightdm/lightdm.conf 2>/dev/null | grep -q '^autologin-user=user$' \
    || fail "autologin missing"
pass "branding and autologin"

log "verify: OK"
