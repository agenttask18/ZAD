#!/usr/bin/env bash
# Fast, rootless checks for the ZAD repository.
#
# These are the checks that catch the defects this repository actually had:
# machine-specific paths, a wallpaper that is not generated, an accent that does
# not switch, a menu template that does not render. They run in a second and
# need no root, no network and no ISO.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO" || exit 1
VERSION="$(cat VERSION)"
ZAD="$REPO/overlay/usr/local/bin/zad"

PASS=0
FAIL=0
ok()  { printf '  ok    %s\n' "$1"; PASS=$((PASS + 1)); }
no()  { printf '  FAIL  %s\n' "$1"; [ -n "${2:-}" ] && printf '        %s\n' "$2"; FAIL=$((FAIL + 1)); }

assert_eq() { # expected actual name
    if [ "$1" = "$2" ]; then ok "$3"; else no "$3" "expected '$1', got '$2'"; fi
}
assert_contains() { # haystack needle name
    case "$1" in *"$2"*) ok "$3" ;; *) no "$3" "missing '$2'" ;; esac
}
assert_status() { # expected name command...
    local want="$1" name="$2"; shift 2
    "$@" >/dev/null 2>&1
    local got=$?
    if [ "$got" -eq "$want" ]; then ok "$name"; else no "$name" "exit $got, expected $want"; fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

printf '\n== syntax ==\n'
for f in scripts/*.sh tests/run.sh overlay/usr/local/bin/zad \
         overlay/usr/local/bin/zad-accent overlay/usr/local/bin/zad-wallpaper \
         overlay/usr/local/bin/toolsofkali; do
    if bash -n "$f" 2>/dev/null; then ok "bash -n ${f#"$REPO"/}"; else no "bash -n ${f#"$REPO"/}"; fi
done

printf '\n== no machine-specific paths ==\n'
if grep -rInE '/home/[a-z_]+/(zad|rootfs|build|overlay|scripts)' scripts Makefile tests 2>/dev/null | grep -q .; then
    no "scripts are free of hard-coded build paths" "$(grep -rInE '/home/[a-z_]+/(zad|rootfs|build|overlay|scripts)' scripts Makefile tests | head -3)"
else
    ok "scripts are free of hard-coded build paths"
fi
if grep -rIn 'zadbuild' scripts Makefile 2>/dev/null | grep -q .; then
    no "scripts do not depend on /tmp/zadbuild"
else
    ok "scripts do not depend on /tmp/zadbuild"
fi

printf '\n== version ==\n'
case "$VERSION" in [0-9]*.[0-9]*.[0-9]*) ok "VERSION looks like a release ($VERSION)" ;; *) no "VERSION looks like a release" ;; esac
if [ ! -e overlay/etc/zad-version ]; then ok "version file is generated at build time, not committed"; else no "version file is generated at build time, not committed"; fi

printf '\n== accents and wallpapers ==\n'
profiles="$(awk '/^\[/ { gsub(/^\[|\]$/, ""); n = tolower($0); gsub(/[^a-z0-9]+/, "-", n); print n }' overlay/usr/share/zad/accents.conf)"
assert_eq "$(printf '%s\n' "$profiles" | grep -c .)" "7" "seven accent profiles"
for slug in $profiles; do
    svg="overlay/usr/share/backgrounds/zad/$slug.svg"
    if [ -f "$svg" ]; then ok "wallpaper exists: $slug"; else no "wallpaper exists: $slug"; fi
    if grep -q 'viewBox="0 0 1920 1080"' "$svg" 2>/dev/null; then ok "wallpaper is 1920x1080: $slug"; else no "wallpaper is 1920x1080: $slug"; fi
    # A killed generator used to leave a 0-byte file that still passed the
    # viewBox check above, so check the document is actually complete.
    if grep -q '</svg>' "$svg" 2>/dev/null && [ "$(wc -c < "$svg")" -gt 500 ]; then
        ok "wallpaper is complete: $slug"
    else
        no "wallpaper is complete: $slug" "truncated or empty — run: make wallpapers"
    fi
done

# Every profile must declare an accent-text colour that clears WCAG AA on ink.
# Teal shipped at 2.49:1 and red-august at 4.49:1, so this is a real regression.
contrast_fail=0
while IFS='|' read -r slug accent atext; do
    [ -n "$slug" ] || continue
    for pair in "$accent" "$atext"; do
        if ! printf '%s' "$pair" | grep -qE '^#[0-9a-fA-F]{6}$'; then
            no "accent colour is valid hex: $slug" "got '$pair'"; contrast_fail=1
        fi
    done
    r="$(awk -v a="$atext" '
        function lin(c) { c = c/255; return (c <= 0.03928) ? c/12.92 : ((c+0.055)/1.055)^2.4 }
        function hex2(s,   i, v, d) { v=0; s=tolower(s)
            for (i=1; i<=length(s); i++) { d=index("0123456789abcdef", substr(s,i,1))-1; v=v*16+d }
            return v }
        function lum(h,   r,g,b) { r=hex2(substr(h,2,2)); g=hex2(substr(h,4,2)); b=hex2(substr(h,6,2))
            return 0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b) }
        BEGIN { l1=lum(a); l2=lum("#0a0a0a"); if (l1<l2){t=l1;l1=l2;l2=t} printf "%.2f", (l1+0.05)/(l2+0.05) }' /dev/null)"
    if awk -v r="$r" 'BEGIN { exit !(r >= 4.5) }'; then
        ok "accent-text meets AA on ink: $slug (${r}:1)"
    else
        no "accent-text meets AA on ink: $slug" "${r}:1 is below 4.5:1"; contrast_fail=1
    fi
done <<EOF
$(awk '/^\[/ { n=substr($0,2,length($0)-2); s=tolower(n); gsub(/[^a-z0-9]+/,"-",s); sub(/^-/,"",s); sub(/-$/,"",s); slug=s; next }
        /^accent=/ { a=substr($0,8); next }
        /^accent-text=/ { print slug "|" a "|" substr($0,13); next }' overlay/usr/share/zad/accents.conf)
EOF

# Regenerate into a scratch directory and compare: committed art must match the
# palette file, or the two will drift.
mkdir -p "$TMP/wall"
ZAD_WALLPAPER_DIR="$TMP/wall" bash scripts/gen-wallpapers.sh >/dev/null 2>&1
if diff -r "$TMP/wall" overlay/usr/share/backgrounds/zad >/dev/null 2>&1; then
    ok "wallpapers are generated from accents.conf"
else
    no "wallpapers are generated from accents.conf" "run: make wallpapers"
fi

printf '\n== zad CLI ==\n'
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/home/.config" ZAD_ROOT="$REPO/overlay" ZAD_NO_X=1
mkdir -p "$HOME"

out="$(bash "$ZAD" version)"
assert_eq "$out" "$VERSION" "zad version"

out="$(bash "$ZAD" accent)"
assert_contains "$out" "accent: blue-hour" "default accent is blue-hour"

out="$(bash "$ZAD" accent list)"
assert_eq "$(printf '%s\n' "$out" | grep -c '^  [ *]')" "7" "zad accent list prints every profile"
assert_contains "$out" "* blue-hour" "current accent is marked"

assert_status 0 "zad accent rose" bash "$ZAD" accent rose
assert_eq "$(cat "$HOME/.config/zad/accent")" "rose" "accent state is saved"
assert_contains "$(cat "$HOME/.config/zad/gtk-accent.css")" "#d4748a" "accent CSS carries the rose colour"
assert_contains "$(cat "$HOME/.config/gtk-3.0/gtk.css")" "gtk-accent.css" "gtk.css imports the accent layer"

assert_status 0 "zad accent 'Blue Hour'" bash "$ZAD" accent "Blue Hour"
assert_eq "$(cat "$HOME/.config/zad/accent")" "blue-hour" "accent names are case-insensitive"

assert_status 1 "unknown accent is rejected" bash "$ZAD" accent nope

# A name with no alphanumerics slugifies to "" — that used to mean "everything"
# and printed the whole accent list before dying with an empty slug.
out="$(bash "$ZAD" accent '!!!' 2>&1)"
assert_status 1 "punctuation-only accent is rejected" bash "$ZAD" accent '!!!'
assert_contains "$out" "unknown accent '!!!'" "punctuation-only accent names the input"
if printf '%s' "$out" | grep -q 'red-august.svg'; then
    no "punctuation-only accent does not dump the wallpaper list"
else
    ok "punctuation-only accent does not dump the wallpaper list"
fi

# A state file left by an older accent list must not win over accents.conf.
mkdir -p "$HOME/.config/zad"
printf 'retired-mood\n' > "$HOME/.config/zad/accent"
out="$(bash "$ZAD" accent)"
assert_contains "$out" "accent: blue-hour" "stale saved accent falls back to the default"
assert_status 0 "stale saved accent does not break the theme switch" bash "$ZAD" accent rose

# The two-accent model: the fill keeps the mood's hue, the text token is legible.
bash "$ZAD" accent teal >/dev/null 2>&1
assert_contains "$(cat "$HOME/.config/zad/gtk-accent.css")" "zad_accent #1b5a55" "accent CSS keeps the true fill colour"
assert_contains "$(cat "$HOME/.config/zad/gtk-accent.css")" "zad_accent_text #568581" "accent CSS sets the readable text colour"
assert_status 0 "reset for the remaining checks" bash "$ZAD" accent "Blue Hour"

# Exercise the X path with a stub: every monitor xfconf reports must be set.
stub="$TMP/bin"
mkdir -p "$stub"
cat > "$stub/xfconf-query" <<'STUB'
#!/bin/sh
case "$*" in
    *" -l") printf '%s\n' \
        /backdrop/screen0/monitor0/workspace0/last-image \
        /backdrop/screen0/monitor0/workspace0/image-style ;;
    *) printf '%s\n' "$*" >> "$ZAD_XFCONF_LOG" ;;
esac
STUB
chmod +x "$stub/xfconf-query"
: > "$TMP/xfconf.log"
ZAD_NO_X=0 ZAD_XFCONF_LOG="$TMP/xfconf.log" PATH="$stub:$PATH" \
    bash "$ZAD" accent teal >/dev/null 2>&1
assert_contains "$(cat "$TMP/xfconf.log")" "last-image -s $REPO/overlay/usr/share/backgrounds/zad/teal.svg" "accent sets the wallpaper on every monitor"
assert_contains "$(cat "$TMP/xfconf.log")" "image-style -s 5" "accent sets the zoom style"

# Back to the default before the wallpaper/status checks.
assert_status 0 "reset to Blue Hour" bash "$ZAD" accent "Blue Hour"

out="$(bash "$ZAD" wallpaper)"
assert_contains "$out" "blue-hour.svg" "zad wallpaper resolves the active profile"

out="$(bash "$ZAD" status)"
assert_contains "$out" "ZAD $VERSION" "zad status is branded"
assert_contains "$out" "Blue Hour" "zad status shows the accent"

printf '\n== zad doctor ==\n'
fake="$TMP/root"
mkdir -p "$fake/etc/lightdm" "$fake/etc/sudoers.d" "$fake/usr/bin" "$fake/usr/sbin" \
         "$fake/usr/local/bin" "$fake/usr/lib/live/boot" "$fake/usr/share/zad" \
         "$fake/usr/share/backgrounds/zad" "$fake/usr/share/backgrounds"
printf 'user:x:1000:1000::/home/user:/bin/bash\n' > "$fake/etc/passwd"
printf 'user ALL=(ALL) NOPASSWD: ALL\n' > "$fake/etc/sudoers.d/90-zad-live"
printf '[Seat:*]\nautologin-user=user\n' > "$fake/etc/lightdm/lightdm.conf"
touch "$fake/etc/lightdm/lightdm-gtk-greeter.conf" \
      "$fake/usr/lib/live/boot/9990-main.sh" \
      "$fake/usr/share/backgrounds/zad-wallpaper.png" \
      "$fake/usr/share/backgrounds/zad/blue-hour.svg"
cp overlay/usr/share/zad/accents.conf "$fake/usr/share/zad/accents.conf"
printf '%s\n' "$VERSION" > "$fake/etc/zad-version"
for b in usr/bin/xfce4-session usr/bin/xfdesktop usr/bin/xfwm4 usr/bin/thunar \
         usr/sbin/lightdm usr/sbin/NetworkManager usr/bin/firefox-esr usr/local/bin/zad; do
    : > "$fake/$b"; chmod +x "$fake/$b"
done
out="$(ZAD_ROOT="$fake" bash "$ZAD" doctor 2>&1)"
assert_status 0 "doctor passes on a complete rootfs" env ZAD_ROOT="$fake" bash "$ZAD" doctor
assert_contains "$out" "all checks passed" "doctor reports success"
rm -f "$fake/usr/bin/xfwm4"
out="$(ZAD_ROOT="$fake" bash "$ZAD" doctor 2>&1 || true)"
assert_contains "$out" "FAIL  missing usr/bin/xfwm4" "doctor names the missing binary"
assert_contains "$out" "1 check(s) failed" "doctor counts failures"

printf '\n== boot menu template ==\n'
grep -q '@VERSION@' boot/grub/grub.cfg.in && ok "menu template has a version placeholder" || no "menu template has a version placeholder"
sed "s|@VERSION@|$VERSION|g" boot/grub/grub.cfg.in > "$TMP/grub.cfg"
if grep -q '@VERSION@' "$TMP/grub.cfg"; then no "menu renders without placeholders"; else ok "menu renders without placeholders"; fi
assert_contains "$(cat "$TMP/grub.cfg")" "ZAD $VERSION" "rendered menu carries the version"

printf '\n== XML ==\n'
if command -v xmllint >/dev/null 2>&1; then
    for f in overlay/etc/xdg/xfce4/panel/default.xml \
             overlay/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml \
             overlay/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml \
             overlay/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml; do
        if xmllint --noout "$f" 2>/dev/null; then ok "xmllint ${f##*/}"; else no "xmllint ${f##*/}"; fi
    done
else
    printf '  skip  xmllint not installed (CI runs it)\n'
fi

printf '\n== docs ==\n'
grep -q "ZAD $VERSION" README.md && ok "README names version $VERSION" || no "README names version $VERSION"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
