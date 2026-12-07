# ZAD — Zero-Age Debian build system
ROOTFS   := ./rootfs
ISO_DIR  := ./iso
OVERLAY  := ./overlay

ISO_NAME := zad-0.2.0-amd64.iso

# Packages without which the image cannot boot or show a desktop.
# live-boot + live-config are what the initramfs uses to find /live/filesystem.squashfs;
# xserver-xorg + xinit are what LightDM/XFCE need to start at all.
REQUIRED := live-boot live-config live-config-systemd \
	xserver-xorg xserver-xorg-core xinit x11-xserver-utils

.PHONY: all image clean bootstrap packages verify boottest

all: image

bootstrap:
	pkexec /usr/sbin/debootstrap --arch=amd64 stable $(ROOTFS) http://deb.debian.org/debian

packages:
	pkexec /usr/sbin/chroot $(ROOTFS) apt update
	pkexec /usr/sbin/chroot $(ROOTFS) apt install -y --no-install-recommends \
		$(REQUIRED) \
		xfce4 xfce4-goodies lightdm lightdm-gtk-greeter \
		network-manager pipewire pipewire-pulse wireplumber \
		firefox-esr thunar mousepad ristretto \
		fonts-jetbrains-mono fonts-noto-core papirus-icon-theme arc-theme \
		btop openssh-server ufw chrony

overlay:
	pkexec cp -a $(OVERLAY)/. $(ROOTFS)/

image: overlay
	mkdir -p $(ISO_DIR)
	# syslinux,grub-efi writes a BIOS *and* a UEFI El Torito entry.
	# Without --bootloader the previous build produced a UEFI-only medium.
	cd $(ISO_DIR) && pkexec lb config --distribution stable --architectures amd64 \
		--bootloader "syslinux,grub-efi" \
		--bootappend-live "boot=live components quiet" \
		--iso-volume "ZAD" \
		--iso-application "ZAD — Zero-Age Debian" \
		--iso-publisher "https://github.com/agenttask18/ZAD"
	cd $(ISO_DIR) && pkexec lb build
	@echo "ISO built: $(ISO_DIR)/live-image-amd64.hybrid.iso"
	@$(MAKE) verify

# Fail loudly instead of publishing an image that cannot boot.
verify:
	@test -f $(ISO_DIR)/live-image-amd64.hybrid.iso || { echo "verify: no ISO"; exit 1; }
	@echo "--- El Torito boot entries (expect one x86 and one UEFI) ---"
	xorriso -indev $(ISO_DIR)/live-image-amd64.hybrid.iso -report_el_torito plain | grep -E "El Torito (boot img|img path)"
	@xorriso -indev $(ISO_DIR)/live-image-amd64.hybrid.iso -report_el_torito plain | grep -q "x86" \
		|| { echo "verify: FAIL — no BIOS boot entry"; exit 1; }
	@echo "--- grub.cfg present ---"
	@xorriso -indev $(ISO_DIR)/live-image-amd64.hybrid.iso -find / -name grub.cfg | grep -q grub.cfg \
		|| { echo "verify: FAIL — no grub.cfg on the medium"; exit 1; }
	@echo "--- live-boot inside the squashfs ---"
	@xorriso -osirrox on -indev $(ISO_DIR)/live-image-amd64.hybrid.iso \
		-extract /live/filesystem.squashfs /tmp/zad-verify.squashfs >/dev/null
	@unsquashfs -l /tmp/zad-verify.squashfs "usr/lib/live/boot/*" >/dev/null 2>&1 \
		|| { echo "verify: FAIL — live-boot missing from the image"; rm -f /tmp/zad-verify.squashfs; exit 1; }
	@rm -f /tmp/zad-verify.squashfs
	@echo "verify: OK"

# Boot-test both firmwares. A build that has not booted must not be tagged.
boottest:
	qemu-system-x86_64 -enable-kvm -m 2048 -cdrom $(ISO_DIR)/live-image-amd64.hybrid.iso -boot d
	qemu-system-x86_64 -enable-kvm -m 2048 -bios /usr/share/OVMF/OVMF.fd \
		-cdrom $(ISO_DIR)/live-image-amd64.hybrid.iso -boot d

clean:
	pkexec rm -rf $(ROOTFS) $(ISO_DIR)
	mkdir -p $(ROOTFS) $(ISO_DIR)
