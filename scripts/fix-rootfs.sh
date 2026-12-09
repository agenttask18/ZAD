#!/bin/bash
# Prepare the debootstrapped rootfs so it can boot as a ZAD live image.
#
# Installs the complete package set the README documents, creates the live
# account, brands the system, rebuilds the initramfs with live-boot, and enables
# the services a live session needs. Idempotent: safe to re-run on the same
# rootfs.
#
# Run through `make packages`, or as root:  sudo scripts/fix-rootfs.sh
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root
require_repo

[ -d "$ROOTFS/etc" ] || die "no rootfs at $ROOTFS (run: make bootstrap)"

export DEBIAN_FRONTEND=noninteractive
export LC_ALL=C
export LANG=C

cleanup() {
    local m
    for m in dev/pts dev proc sys; do
        mountpoint -q "$ROOTFS/$m" && umount -l "$ROOTFS/$m" || true
    done
}
trap cleanup EXIT

log "bind-mounting pseudo filesystems"
for m in dev dev/pts proc sys; do
    [ -d "/$m" ] || continue
    mkdir -p "$ROOTFS/$m"
    mountpoint -q "$ROOTFS/$m" || mount --bind "/$m" "$ROOTFS/$m"
done
cp -f /etc/resolv.conf "$ROOTFS/etc/resolv.conf"

log "installing a policy-rc.d that blocks service starts inside the chroot"
cat > "$ROOTFS/usr/sbin/policy-rc.d" <<'EOF'
#!/bin/sh
exit 101
EOF
chmod +x "$ROOTFS/usr/sbin/policy-rc.d"

log "apt-get update"
in_rootfs apt-get update

log "finishing any interrupted dpkg state"
in_rootfs dpkg --configure -a

# The set the README promises, with --no-install-recommends: every package is
# listed explicitly, so no recommended package (a window manager, xfdesktop,
# a greeter) can silently go missing again.
pkgs=(
    # live chain
    live-boot live-boot-initramfs-tools live-config live-config-systemd
    # X server and session plumbing
    xserver-xorg xserver-xorg-core xserver-xorg-video-all xserver-xorg-input-all
    xinit x11-xserver-utils x11-utils dbus-x11 upower polkitd pkexec
    # desktop
    xfce4 xfce4-session xfce4-panel xfce4-terminal xfce4-settings
    xfce4-power-manager xfce4-notifyd xfce4-whiskermenu-plugin
    xfce4-pulseaudio-plugin xfce4-screenshooter
    xfwm4 xfdesktop4 thunar thunar-volman gvfs gvfs-backends
    # login
    lightdm lightdm-gtk-greeter
    # network, audio
    network-manager network-manager-gnome
    pipewire pipewire-pulse wireplumber alsa-utils
    # apps and look
    firefox-esr arc-theme papirus-icon-theme librsvg2-common
    fonts-inter fonts-noto-core fonts-jetbrains-mono fonts-dejavu-core
    xdg-utils xdg-user-dirs
    # kernel + firmware (debootstrap does not install a kernel)
    linux-image-amd64 firmware-linux-free
    # system
    sudo less nano curl wget ca-certificates
    btop ufw chrony
)

# openssh-server is deliberately NOT installed. The live account has a public
# password (user/live) and NOPASSWD sudo, so an sshd that anyone enabled would
# hand out a root shell on the LAN. `zad extras` can add it on a system that is
# installed to disk, where the account has a real password.

log "installing ${#pkgs[@]} packages"
in_rootfs apt-get install -y --no-install-recommends "${pkgs[@]}"

log "creating the live account (user / live)"
chroot "$ROOTFS" /bin/bash -s <<'EOF'
set -e
if ! getent group user >/dev/null; then groupadd -g 1000 user; fi
if ! getent passwd user >/dev/null; then
    useradd -u 1000 -g 1000 -m -d /home/user -s /bin/bash -c "ZAD Live User" user
fi
echo "user:live" | chpasswd

groups="sudo,audio,video,plugdev"
for g in netdev bluetooth lpadmin cdrom floppy dip scanner; do
    getent group "$g" >/dev/null && groups="$groups,$g"
done
usermod -aG "$groups" user

printf 'user ALL=(ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/90-zad-live
chmod 0440 /etc/sudoers.d/90-zad-live
visudo -c -f /etc/sudoers.d/90-zad-live >/dev/null

mkdir -p /home/user/Desktop /home/user/Documents
cp -a /etc/skel/. /home/user/ 2>/dev/null || true
chown -R 1000:1000 /home/user
EOF

log "branding"
printf '%s\n' "$VERSION" > "$ROOTFS/etc/zad-version"
cat > "$ROOTFS/usr/lib/os-release" <<EOF
PRETTY_NAME="ZAD $VERSION (Zero-Age Debian)"
NAME="ZAD"
VERSION_ID="$VERSION"
VERSION="$VERSION (trixie)"
VERSION_CODENAME=trixie
ID=debian
ID_LIKE=debian
HOME_URL="https://github.com/agenttask18/ZAD"
SUPPORT_URL="https://github.com/agenttask18/ZAD/issues"
BUG_REPORT_URL="https://github.com/agenttask18/ZAD/issues"
ZAD_VERSION="$VERSION"
ZAD_BASE="Debian 13 (trixie)"
EOF
ln -sf ../usr/lib/os-release "$ROOTFS/etc/os-release"
printf 'ZAD %s — Zero-Age Debian (\\n \\l)\n\n' "$VERSION" > "$ROOTFS/etc/issue"

log "initramfs: MODULES=most + live-boot hook"
conf="$ROOTFS/etc/initramfs-tools/initramfs.conf"
grep -q '^MODULES=' "$conf" 2>/dev/null || echo 'MODULES=most' >> "$conf"
in_rootfs update-initramfs -u -k all

log "enabling the live session services"
chroot "$ROOTFS" systemctl enable lightdm NetworkManager >/dev/null 2>&1 || true
chroot "$ROOTFS" systemctl set-default graphical.target >/dev/null 2>&1 || {
    ln -sf /lib/systemd/system/graphical.target "$ROOTFS/etc/systemd/system/default.target"
}

log "removing policy-rc.d so services DO start at boot"
rm -f "$ROOTFS/usr/sbin/policy-rc.d"

log "cleaning apt state"
in_rootfs apt-get clean
rm -rf "$ROOTFS"/var/lib/apt/lists/* "$ROOTFS"/var/lib/apt/lists/partial \
       "$ROOTFS"/var/cache/apt/archives/*.deb 2>/dev/null || true
rm -rf "$ROOTFS"/tmp/* "$ROOTFS"/var/tmp/* 2>/dev/null || true
rm -f "$ROOTFS/etc/machine-id" "$ROOTFS/var/lib/dbus/machine-id" 2>/dev/null || true
: > "$ROOTFS/etc/machine-id"

log "RESULT"
printf '    packages: %s\n' "$(grep -c '^Package:' "$ROOTFS/var/lib/dpkg/status")"
printf '    initrd:   %s\n' "$(ls -lh "$ROOTFS"/boot/initrd.img-* | awk '{print $5, $9}')"
if command -v lsinitramfs >/dev/null 2>&1; then
    printf '    live:     %s script(s), %s hook(s)\n' \
        "$(lsinitramfs "$ROOTFS"/boot/initrd.img-* 2>/dev/null | grep -cE '^scripts/live$')" \
        "$(lsinitramfs "$ROOTFS"/boot/initrd.img-* 2>/dev/null | grep -c '^lib/live/boot/')"
else
    printf '    live:     install initramfs-tools on the host to count the hooks\n'
fi
printf '    xorg:     %s\n' "$(test -x "$ROOTFS/usr/lib/xorg/Xorg" && echo present || echo MISSING)"
printf '    user:     %s\n' "$(grep '^user:' "$ROOTFS/etc/passwd")"
printf '    version:  %s\n' "$(cat "$ROOTFS/etc/zad-version")"
echo "DONE"
