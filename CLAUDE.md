# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Current state

This repository is a beginner course on building a small Linux system, for students on Ubuntu Desktop.

- `README.md` is the full course (Episodes 0-9) and the source of truth for all code.
- `docs/episode-N/` holds the Medium article, video script and screenshot for an episode. The code in them must stay identical to the README, except that video scripts leave out comments.
- `linux-os/` is the course project after Episode 9: the bootloader stages, `init/init.c` (PID 1), `rootfs/` (archive list and GRUB menu) and `scripts/`. `bootloader/boot.asm` is the Episode 1 boot sector. The kernel source stays outside the repository, in `~/kernel-src/linux-7.4`.
- `linux-os/build/` is generated and ignored by git. `bzImage` and `gen_init_cpio` must be copied into it from the compiled kernel source (README, Episode 5).

Course text uses Vim for editing and Ubuntu Desktop instructions only.

## Commands

There is no Makefile or test suite. From `linux-os/`:

```sh
bash scripts/run-boot.sh    # build and boot the two-stage bootloader
bash scripts/run-linux.sh   # build /init and the initramfs, boot them with the kernel
bash scripts/run-disk.sh    # boot the last kernel and initramfs with our own bootloader
bash scripts/make-iso.sh    # pack the last build into build/tiny-linux.iso
```

For the Episode 1 boot sector alone, with `nasm` and `qemu-system-x86` installed, run these from `linux-os/`:

```sh
# Assemble the boot sector
nasm -f bin bootloader/boot.asm -o build/boot.bin

# Write it to sector 0 of the existing 16 MiB raw disk image
# (conv=notrunc is required, otherwise dd truncates the image to 512 bytes)
dd if=build/boot.bin of=build/tiny-disk.img conv=notrunc

# Create the image first if it is missing
truncate -s 16M build/tiny-disk.img

# Boot headless and check the output; the guest never exits, hence the timeout
timeout 8 qemu-system-x86_64 -drive format=raw,file=build/tiny-disk.img -display none -debugcon stdio
```

A successful boot prints `Welcome to Tiny Linux!`.

## Boot sector notes

- The code runs in 16-bit real mode at `0x7C00`, with all segments zeroed and the stack growing down from `0x7C00`.
- Each character is printed twice: to the screen through BIOS `int 0x10`, and to I/O port `0xE9`, QEMU's debug console. The port `0xE9` copy is what makes the headless check above work, so keep it when changing the print code.
- Code and data must fit in 510 bytes, followed by the `0xAA55` signature. If they don't, the `times 510 - ($ - $$)` line makes NASM fail with a negative `times` value.
