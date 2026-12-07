#!/bin/bash
# Repair the ZAD rootfs so it can actually boot as a live image and reach a desktop.
# Run as root (invoked through pkexec from the Makefile / build session).
set -euo pipefail

R=/home/kae_cilius/zad/rootfs
export DEBIAN_FRONTEND=noninteractive
export LC_ALL=C
export LANG=C

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

[ -d "$R/etc" ] || { echo "no rootfs at $R"; exit 1; }

cleanup() {
    for m in dev proc sys; do
        mountpoint -q "$R/$m" && umount -l "$R/$m" || true
    done
}
trap cleanup EXIT

log "bind-mounting pseudo filesystems"
for m in dev proc sys; do
    mountpoint -q "$R/$m" || mount --bind "/$m" "$R/$m"
done
cp -f /etc/resolv.conf "$R/etc/resolv.conf"

log "installing a policy-rc.d that blocks service starts inside the chroot"
cat > "$R/usr/sbin/policy-rc.d" <<'EOF'
#!/bin/sh
exit 101
EOF
chmod +x "$R/usr/sbin/policy-rc.d"

log "apt-get update"
chroot "$R" apt-get update

log "finishing any interrupted dpkg state left by the broken 0.2.0 build"
chroot "$R" dpkg --configure -a || true
chroot "$R" apt-get -f install -y || true

log "installing live-boot / live-config (the boot chain)"
chroot "$R" apt-get install -y --no-install-recommends \
    live-boot live-boot-initramfs-tools live-config live-config-systemd

log "installing the X server + session plumbing"
chroot "$R" apt-get install -y --no-install-recommends \
    xserver-xorg xserver-xorg-core xserver-xorg-video-all xserver-xorg-input-all \
    xinit x11-xserver-utils x11-utils dbus-x11 \
    xfce4-session xfce4-terminal xfce4-panel \
    upower polkitd pkexec \
    sudo less nano

log "creating the live account (user / live)"
chroot "$R" /bin/bash -c '
    set -e
    if ! getent group user >/dev/null; then groupadd -g 1000 user; fi
    if ! getent passwd user >/dev/null; then
        useradd -u 1000 -g 1000 -m -d /home/user -s /bin/bash -c "ZAD Live User" user
    fi
    echo "user:live" | chpasswd
    usermod -aG sudo,audio,video,plugdev,netdev,bluetooth,lpadmin,cdrom,floppy,dip,scanner user 2>/dev/null || true
    printf "user ALL=(ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/90-zad-live
    chmod 0440 /etc/sudoers.d/90-zad-live
    mkdir -p /home/user/Desktop /home/user/Documents
    cp -a /etc/skel/. /home/user/ 2>/dev/null || true
    chown -R 1000:1000 /home/user
    echo "user:live" > /dev/null
'

log "updating /etc/initramfs-tools config (MODULES=most, live hook)"
grep -q '^MODULES=' "$R/etc/initramfs-tools/initramfs.conf" 2>/dev/null \
    || echo 'MODULES=most' >> "$R/etc/initramfs-tools/initramfs.conf"

log "rebuilding the initramfs (this is what was truncated in 0.2.0)"
chroot "$R" update-initramfs -u -k all

log "removing policy-rc.d so services DO start at boot"
rm -f "$R/usr/sbin/policy-rc.d"

log "cleaning apt state to keep the squashfs small"
chroot "$R" apt-get clean
rm -rf "$R/var/lib/apt/lists"/* "$R/var/lib/apt/lists/partial" 2>/dev/null || true
rm -rf "$R/tmp"/* "$R/var/tmp"/* 2>/dev/null || true
rm -f "$R/etc/machine-id" "$R/var/lib/dbus/machine-id" 2>/dev/null || true
: > "$R/etc/machine-id" 2>/dev/null || true

log "RESULT"
echo "--- packages now: $(grep -c '^Package:' "$R/var/lib/dpkg/status")"
echo "--- initrd:"
ls -lh "$R"/boot/initrd.img-*
echo "--- live scripts inside the initramfs:"
lsinitramfs "$R"/boot/initrd.img-* 2>/dev/null | grep -E '^scripts/live$|^lib/live/boot/' | head -5
echo "--- xorg binary:"
ls -l "$R/usr/lib/xorg/Xorg" "$R/usr/bin/Xorg" 2>/dev/null | head -2
echo "--- live user:"
grep '^user:' "$R/etc/passwd"
echo "DONE"
