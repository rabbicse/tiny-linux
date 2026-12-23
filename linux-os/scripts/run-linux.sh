#!/usr/bin/env bash
# Build /init and the initramfs, then boot them with the kernel.
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

 qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
 -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
