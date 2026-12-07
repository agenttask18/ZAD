#!/bin/bash
# Fix ownership left behind by the old `cp -a` overlay, apply the overlay, and
# build the squashfs. Root required (mksquashfs must read /etc/shadow, /etc/sudoers).
set -euo pipefail
R=/home/kae_cilius/zad/rootfs
OUT=/home/kae_cilius/zad/build
log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

log "normalising ownership of /etc and /usr (were uid 1000)"
chown root:root "$R/etc" "$R/usr"
find "$R/etc" "$R/usr" -uid 1000 -exec chown root:root {} + 2>/dev/null || true
chmod 0755 "$R/etc/polkit-1" "$R/etc/polkit-1/rules.d" 2>/dev/null || true

log "applying overlay"
cp -a /home/kae_cilius/zad/overlay/. "$R"/
chown root:root "$R/etc" "$R/usr" 2>/dev/null || true
find "$R/etc" "$R/usr" -uid 1000 -exec chown root:root {} + 2>/dev/null || true
# skel must be root-owned; the live user gets copies at first login
chown -R root:root "$R/etc/skel" "$R/etc/xdg" 2>/dev/null || true
chown -R 1000:1000 "$R/home/user"

log "live-image hygiene"
: > "$R/etc/fstab"
: > "$R/etc/machine-id"
rm -f "$R/etc/resolv.conf"
rm -rf "$R/var/lib/apt/lists"/* "$R/var/cache/apt/archives"/*.deb
rm -rf "$R/tmp"/* "$R/var/tmp"/* "$R/root/.bash_history" 2>/dev/null || true
chmod 1777 "$R/tmp" "$R/var/tmp"

log "sanity: lightdm autologin + sudoers"
grep -q '^autologin-user=user$' "$R/etc/lightdm/lightdm.conf" && echo "autologin: OK"
test -f "$R/etc/sudoers.d/90-zad-live" && echo "sudoers: OK"
stat -c '%U:%G %a %n' "$R/etc" "$R/usr" "$R/etc/passwd" "$R/etc/shadow" "$R/etc/sudoers.d/90-zad-live"

log "building filesystem.squashfs (gzip, 2 threads)"
mkdir -p "$OUT"
rm -f "$OUT/filesystem.squashfs"
mksquashfs "$R" "$OUT/filesystem.squashfs" \
    -comp gzip -b 131072 -noappend -processors 2 -mem 512M \
    -wildcards -e "proc/*" "sys/*" "dev/*" "run/*" "tmp/*" "var/tmp/*" \
    -no-recovery 2>&1 | tail -12

log "RESULT"
ls -lh "$OUT/filesystem.squashfs"
df -B1 / | tail -1 | awk '{printf "free: %.2f GiB\n", $4/1073741824}'
