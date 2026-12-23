#!/usr/bin/env bash
# Put our bootloader, the kernel and the initramfs on one disk, and boot it.
set -e

DISK=build/linux-disk.img
KERNEL=build/bzImage
INITRD=build/initramfs.gz

# Work out where everything goes, in sectors of 512 bytes.
KERNEL_LBA=64
KERNEL_SECTORS=$(( ($(stat -c %s "$KERNEL") + 511) / 512 ))
INITRD_LBA=$(( KERNEL_LBA + KERNEL_SECTORS ))
INITRD_BYTES=$(stat -c %s "$INITRD")

nasm -f bin bootloader/stage1.asm -o build/stage1.bin
nasm -f bin bootloader/stage2-linux.asm -o build/stage2-linux.bin \
  -D KERNEL_LBA=$KERNEL_LBA -D KERNEL_SECTORS=$KERNEL_SECTORS \
  -D INITRD_LBA=$INITRD_LBA -D INITRD_BYTES=$INITRD_BYTES

truncate -s 64M "$DISK"
dd if=build/stage1.bin       of="$DISK" bs=512 seek=0 conv=notrunc status=none
dd if=build/stage2-linux.bin of="$DISK" bs=512 seek=1 conv=notrunc status=none
dd if="$KERNEL" of="$DISK" bs=512 seek=$KERNEL_LBA conv=notrunc status=none
dd if="$INITRD" of="$DISK" bs=512 seek=$INITRD_LBA conv=notrunc status=none

qemu-system-x86_64 -m 512M -drive format=raw,file="$DISK" -nic none -no-reboot "$@"
