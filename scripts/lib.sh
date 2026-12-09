#!/bin/bash
# Shared paths and helpers for the ZAD build. Source this, do not run it.
#
# Every path is derived from the location of this file, so the repository can be
# cloned anywhere. `REPO`, `ROOTFS` and `BUILD` can still be overridden from the
# environment when a caller needs to.
#
# shellcheck shell=bash

ZAD_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(cd "$ZAD_LIB_DIR/.." && pwd)}"

VERSION="${VERSION:-$(cat "$REPO/VERSION")}"
ROOTFS="${ROOTFS:-$REPO/rootfs}"
BUILD="${BUILD:-$REPO/build}"
ISO="${ISO:-$REPO/zad-$VERSION-amd64.iso}"
ISODIR="$BUILD/isoroot"
SQUASH="$BUILD/filesystem.squashfs"
INSTALLER="$BUILD/installer"

export REPO ROOTFS BUILD ISO ISODIR SQUASH INSTALLER VERSION

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

require_root() {
    [ "$(id -u)" -eq 0 ] || die "must run as root (try: sudo /bin/bash $0)"
}

require_repo() {
    [ -d "$REPO/overlay" ] || die "not a ZAD checkout: $REPO"
    [ -f "$REPO/VERSION" ] || die "missing $REPO/VERSION"
}

# Run a command inside the target rootfs with a predictable environment.
in_rootfs() {
    chroot "$ROOTFS" /usr/bin/env -i \
        HOME=/root PATH=/usr/sbin:/usr/bin:/sbin:/bin \
        DEBIAN_FRONTEND=noninteractive LC_ALL=C LANG=C \
        "$@"
}

# Best-effort guess of the kernel package version installed in the rootfs.
rootfs_kernel_version() {
    local k
    k="$(ls -1 "$ROOTFS"/boot/vmlinuz-* 2>/dev/null | sed 's|.*/vmlinuz-||' | sort -V | tail -1 || true)"
    printf '%s' "$k"
}
