#!/usr/bin/env bash
# Build the bootloader, write it to the disk image, and boot it.
set -e                      # Stop at the first error.

DISK=build/tiny-disk.img

nasm -f bin bootloader/stage1.asm -o build/stage1.bin
nasm -f bin bootloader/stage2.asm -o build/stage2.bin

truncate -s 16M "$DISK"
dd if=build/stage1.bin of="$DISK" bs=512 seek=0 conv=notrunc status=none
dd if=build/stage2.bin of="$DISK" bs=512 seek=1 conv=notrunc status=none

qemu-system-x86_64 -drive format=raw,file="$DISK" -nic none -no-reboot "$@"
