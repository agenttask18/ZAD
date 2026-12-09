#!/bin/bash
# Fetch the Debian installer payloads that ZAD puts on the medium.
#
# ZAD does not reimplement an installer: it boots Debian's own netboot
# `linux` + `initrd.gz`, both text and graphical. This script downloads them
# into $BUILD/installer and verifies every file against the SHA256SUMS that
# Debian publishes for the same image set.
#
# Usage: scripts/fetch-installer.sh [--force]
# Env:   DEBIAN_SUITE (default trixie), ZAD_MIRROR (default deb.debian.org),
#        ZAD_SKIP_INSTALLER_VERIFY=1 to bypass the checksum step.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_repo

SUITE="${DEBIAN_SUITE:-trixie}"
MIRROR="${ZAD_MIRROR:-https://deb.debian.org/debian}"
BASE="$MIRROR/dists/$SUITE/main/installer-amd64/current/images"
NETBOOT="$BASE/netboot"
FORCE=0
[ "${1:-}" = "--force" ] && FORCE=1

command -v curl >/dev/null || die "curl is required"
command -v sha256sum >/dev/null || die "sha256sum is required"

mkdir -p "$INSTALLER/text" "$INSTALLER/gtk"

download() { # url dest
    local url="$1" dest="$2"
    if [ -s "$dest" ] && [ "$FORCE" -eq 0 ]; then
        log "cached: ${dest#"$REPO"/}"
        return 0
    fi
    log "download: $url"
    curl -fsSL --retry 3 --retry-delay 2 -o "$dest.part" "$url" \
        || die "download failed: $url"
    mv "$dest.part" "$dest"
}

verify() { # sums_file relative_path file
    local sums="$1" rel="$2" file="$3" want got
    [ "${ZAD_SKIP_INSTALLER_VERIFY:-0}" = "1" ] && return 0
    want="$(awk -v p="./$rel" '$2 == p { print $1; exit }' "$sums")"
    [ -n "$want" ] || die "no checksum for $rel in SHA256SUMS"
    got="$(sha256sum "$file" | awk '{ print $1 }')"
    [ "$want" = "$got" ] || die "checksum mismatch for $rel (want $want, got $got)"
    printf '    sha256 ok: %s\n' "$rel"
}

SUMS="$INSTALLER/SHA256SUMS"
download "$BASE/SHA256SUMS" "$SUMS"

download "$NETBOOT/debian-installer/amd64/linux"     "$INSTALLER/text/linux"
download "$NETBOOT/debian-installer/amd64/initrd.gz" "$INSTALLER/text/initrd.gz"
download "$NETBOOT/gtk/debian-installer/amd64/linux"     "$INSTALLER/gtk/linux"
download "$NETBOOT/gtk/debian-installer/amd64/initrd.gz" "$INSTALLER/gtk/initrd.gz"

verify "$SUMS" "netboot/debian-installer/amd64/linux"     "$INSTALLER/text/linux"
verify "$SUMS" "netboot/debian-installer/amd64/initrd.gz" "$INSTALLER/text/initrd.gz"
verify "$SUMS" "netboot/gtk/debian-installer/amd64/linux"     "$INSTALLER/gtk/linux"
verify "$SUMS" "netboot/gtk/debian-installer/amd64/initrd.gz" "$INSTALLER/gtk/initrd.gz"

# A truncated or HTML-error download is the classic failure; make it loud.
for f in "$INSTALLER/text/linux" "$INSTALLER/gtk/linux"; do
    [ "$(stat -c %s "$f")" -gt 1000000 ] || die "suspiciously small kernel: $f"
done
for f in "$INSTALLER/text/initrd.gz" "$INSTALLER/gtk/initrd.gz"; do
    [ "$(stat -c %s "$f")" -gt 10000000 ] || die "suspiciously small initrd: $f"
done

log "installer payload ready"
ls -lh "$INSTALLER"/text "$INSTALLER"/gtk | sed 's/^/    /'
