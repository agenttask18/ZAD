# ZAD — Zero-Age Debian build system
ROOTFS := ./rootfs
ISO_DIR := ./iso
OVERLAY := ./overlay

.PHONY: all image clean bootstrap packages

all: image

bootstrap:
	pkexec /usr/sbin/debootstrap --arch=amd64 stable $(ROOTFS) http://deb.debian.org/debian

packages:
	pkexec /usr/sbin/chroot $(ROOTFS) apt update
	pkexec /usr/sbin/chroot $(ROOTFS) apt install -y --no-install-recommends \
		xfce4 xfce4-goodies lightdm lightdm-gtk-greeter \
		network-manager pipewire pipewire-pulse wireplumber \
		firefox-esr thunar mousepad ristretto \
		fonts-jetbrains-mono fonts-noto-core papirus-icon-theme arc-theme \
		btop openssh-server ufw chrony

overlay:
	pkexec cp -a $(OVERLAY)/. $(ROOTFS)/

image: overlay
	mkdir -p $(ISO_DIR)
	cd $(ISO_DIR) && pkexec lb config --distribution stable --architectures amd64 \
		--debian-installer live --bootappend-live "boot=live components quiet"
	cd $(ISO_DIR) && pkexec lb build
	@echo "ISO built: $(ISO_DIR)/live-image-amd64.hybrid.iso"

clean:
	pkexec rm -rf $(ROOTFS) $(ISO_DIR)
	mkdir -p $(ROOTFS) $(ISO_DIR)