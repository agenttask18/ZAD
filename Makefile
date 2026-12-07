# ZAD — Zero-Age Debian build system
#
#   make bootstrap   debootstrap a Debian stable rootfs into ./rootfs
#   make packages    chroot + apt: live-boot, live-config, X server, XFCE extras
#   make squashfs    apply ./overlay and build ./build/filesystem.squashfs
#   make iso         assemble the hybrid ISO (BIOS + UEFI, live + Debian installer)
#   make verify      assert the medium really has both boot records and a boot menu
#   make boottest    boot it in QEMU under BIOS and UEFI
#
# Root is needed for the chroot, for reading /etc/shadow when building the
# squashfs, and never for anything else. Everything goes through pkexec, so the
# password is entered in a desktop dialog and never on a command line.

ROOTFS   := ./rootfs
BUILD    := ./build
ISO      := zad-0.2.1-amd64.iso

.PHONY: all bootstrap packages squashfs iso verify boottest clean

all: iso

bootstrap:
	pkexec /usr/sbin/debootstrap --arch=amd64 trixie $(ROOTFS) http://deb.debian.org/debian

# The package set in 0.2.0 was missing live-boot/live-config/xserver-xorg/xinit,
# which is why that image could not boot. scripts/fix-rootfs.sh installs exactly
# what is needed and rebuilds the initramfs.
packages:
	pkexec /bin/bash scripts/fix-rootfs.sh

squashfs:
	pkexec /bin/bash scripts/make-squashfs.sh

iso:
	/bin/bash scripts/make-iso.sh
	@$(MAKE) verify

verify:
	@test -f $(ISO) || { echo "verify: FAIL — no $(ISO)"; exit 1; }
	@echo "--- El Torito boot records (expect one BIOS, one UEFI) ---"
	@xorriso -indev $(ISO) -report_el_torito plain | grep -E "El Torito (boot img|img path)"
	@xorriso -indev $(ISO) -report_el_torito plain | grep -q "BIOS" \
		|| { echo "verify: FAIL — no BIOS boot record"; exit 1; }
	@xorriso -indev $(ISO) -report_el_torito plain | grep -q "UEFI" \
		|| { echo "verify: FAIL — no UEFI boot record"; exit 1; }
	@echo "--- boot menu on the medium ---"
	@xorriso -indev $(ISO) -find /boot/grub/grub.cfg 2>/dev/null | grep -q grub.cfg \
		|| { echo "verify: FAIL — no grub.cfg"; exit 1; }
	@echo "--- installer payload ---"
	@xorriso -indev $(ISO) -find /install -name initrd.gz 2>/dev/null | grep -c initrd.gz \
		| grep -q 2 || { echo "verify: FAIL — need text + graphical d-i initrd"; exit 1; }
	@echo "--- live-boot inside the squashfs ---"
	@rm -f /tmp/zad-verify.squashfs
	@xorriso -osirrox on -indev $(ISO) \
		-extract /live/filesystem.squashfs /tmp/zad-verify.squashfs >/dev/null 2>&1
	@unsquashfs -l /tmp/zad-verify.squashfs "usr/lib/live/boot/*" >/dev/null 2>&1 \
		|| { echo "verify: FAIL — live-boot missing from the squashfs"; rm -f /tmp/zad-verify.squashfs; exit 1; }
	@rm -f /tmp/zad-verify.squashfs
	@echo "verify: OK"

boottest:
	@echo "=== BIOS ==="
	qemu-system-x86_64 -enable-kvm -m 1600 -smp 2 -cdrom $(ISO) -boot d -no-reboot
	@echo "=== UEFI (OVMF) ==="
	@cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/OVMF_VARS.fd
	qemu-system-x86_64 -enable-kvm -m 1600 -smp 2 \
		-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
		-drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd \
		-cdrom $(ISO) -boot d -no-reboot

clean:
	pkexec rm -rf $(ROOTFS) $(BUILD)
	rm -f $(ISO) $(ISO).sha256
