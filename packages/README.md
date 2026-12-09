# Deprecated

This directory is not used by the build and nothing here is shipped on the ISO.

- `os-report` was an out-of-tree helper that read `/etc/zad-version`; that file
  is now created at build time and `zad status` replaces the script.
- `os-zad-look` is an unpackaged `DEBIAN/control` file that depends on package
  names (`bibata-cursor-theme`, `fonts-inter`, `pywal`) that do not all exist in
  Debian trixie, so it was never installable as written.

Both are kept only because removing tracked files is the maintainer's call.
The live system gets everything through `overlay/` and the package list in
`scripts/fix-rootfs.sh`.
