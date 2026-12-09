# ZAD — Zero-Age Debian build system
#
#   make deps        check the host tools and print how to install what is missing
#   make bootstrap   debootstrap a Debian stable rootfs into ./rootfs
#   make packages    chroot + apt: the full desktop, live user, initramfs
#   make installer   fetch Debian's netboot installer payloads (text + graphical)
#   make wallpapers  regenerate the accent wallpapers from accents.conf
#   make squashfs    apply ./overlay and build ./build/filesystem.squashfs
#   make iso         assemble the hybrid ISO, then run verify
#   make verify      read the ISO back and assert it is a ZAD medium
#   make test        run the fast, rootless test suite
#   make boottest    boot the ISO in QEMU under BIOS and UEFI
#
# Root is needed for the chroot, the overlay ownership fix and mksquashfs.
# ROOT_CMD defaults to pkexec (desktop password dialog); use `make ROOT_CMD=sudo`
# on a server or in CI.

SHELL     := /bin/bash
VERSION   := $(shell cat VERSION)
ROOTFS    := ./rootfs
BUILD     := ./build
ISO       := zad-$(VERSION)-amd64.iso
ROOT_CMD  ?= pkexec
DEBOOTSTRAP := $(shell command -v debootstrap || echo /usr/sbin/debootstrap)

.PHONY: all deps bootstrap packages installer wallpapers squashfs iso verify test boottest clean help

all: iso

help:
	@sed -n '2,20p' Makefile | sed 's/^# \{0,1\}//'

deps:
	@missing=""; \
	for t in debootstrap mksquashfs xorriso grub-mkimage mformat mcopy unsquashfs sha256sum curl; do \
	    command -v $$t >/dev/null 2>&1 || missing="$$missing $$t"; \
	done; \
	if [ -d /usr/lib/grub/x86_64-efi ]; then :; else missing="$$missing grub-efi"; fi; \
	if [ -n "$$missing" ]; then \
	    echo "missing host tools:$$missing"; \
	    echo "Debian/Ubuntu: sudo apt-get install debootstrap squashfs-tools xorriso \\"; \
	    echo "               grub-pc-bin grub-efi-amd64-bin mtools curl"; \
	    exit 1; \
	fi; \
	echo "host tools: OK"

bootstrap: deps
	$(ROOT_CMD) $(DEBOOTSTRAP) --arch=amd64 trixie $(ROOTFS) http://deb.debian.org/debian

# The package set lives in scripts/fix-rootfs.sh and is the same one the README
# documents; keep the two in step.
packages:
	$(ROOT_CMD) /bin/bash scripts/fix-rootfs.sh

installer:
	/bin/bash scripts/fetch-installer.sh

wallpapers:
	/bin/bash scripts/gen-wallpapers.sh

squashfs: wallpapers
	$(ROOT_CMD) /bin/bash scripts/make-squashfs.sh

iso: installer squashfs
	/bin/bash scripts/make-iso.sh
	@$(MAKE) --no-print-directory verify

verify:
	@/bin/bash scripts/verify-iso.sh

test:
	@/bin/bash tests/run.sh

boottest:
	@test -f $(ISO) || { echo "no $(ISO) — run make iso"; exit 1; }
	@KVM=""; if [ -w /dev/kvm ]; then KVM="-enable-kvm"; else \
	    echo "warning: /dev/kvm is not writable — booting without KVM (slow)"; fi; \
	echo "=== BIOS ==="; \
	qemu-system-x86_64 $$KVM -m 2048 -smp 2 -cdrom $(ISO) -boot d -no-reboot; \
	echo "=== UEFI (OVMF) ==="; \
	test -f /usr/share/OVMF/OVMF_VARS_4M.fd || { echo "install ovmf"; exit 1; }; \
	cp /usr/share/OVMF/OVMF_VARS_4M.fd $(BUILD)/OVMF_VARS.fd; \
	qemu-system-x86_64 $$KVM -m 2048 -smp 2 \
		-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
		-drive if=pflash,format=raw,file=$(BUILD)/OVMF_VARS.fd \
		-cdrom $(ISO) -boot d -no-reboot

clean:
	$(ROOT_CMD) rm -rf $(ROOTFS) $(BUILD)
	rm -f $(ISO) $(ISO).sha256
