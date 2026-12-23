#!/usr/bin/env bash
# Pack the kernel, the initramfs and GRUB into a bootable ISO.
set -e

mkdir -p build/iso/boot/grub
cp build/bzImage build/initramfs.gz build/iso/boot/
cp rootfs/grub.cfg build/iso/boot/grub/

grub-mkrescue -o build/tiny-linux.iso build/iso
