# How Mehmet Linux was built, step by step

This guide explains how [Mehmet Linux](https://github.com/rabbicse/mehmet-linux) was made, from an empty folder to a system that installs itself on a hard disk. It follows the repository's code and commit history, and it tells you how to build each stage yourself.

It is written for students who know basic C and the Linux terminal. If you have followed the [Tiny Linux course](../README.md) in this repository, you already know most of the ideas. [Part 6](#part-6-how-it-differs-from-tiny-linux) lists what is different.

## Contents

- [Part 1: What was built](#part-1-what-was-built)
- [Part 2: Build the finished system](#part-2-build-the-finished-system)
- [Part 3: Where everything is](#part-3-where-everything-is)
- [Part 4: How it was built, stage by stage](#part-4-how-it-was-built-stage-by-stage)
- [Part 5: How it is tested](#part-5-how-it-is-tested)
- [Part 6: How it differs from Tiny Linux](#part-6-how-it-differs-from-tiny-linux)
- [Part 7: Limits and small mistakes](#part-7-limits-and-small-mistakes)
- [Build it again from an empty folder](#build-it-again-from-an-empty-folder)

---

## Part 1: What was built

Mehmet Linux is three things in one repository:

1. **A boot sector and a bootloader** in assembly. They show how a PC starts, and end in 64-bit mode. They do not load Linux.
2. **A live Linux system** on an ISO: GRUB, a very small Linux 7.3.9 kernel, and `/init`, a C program with its own small shell.
3. **An installer.** You type `install vda`, and the system copies itself to a hard disk. After that it starts without the ISO and keeps your files.

This is the path from power-on to the prompt:

```text
BIOS → GRUB → Linux kernel → /init (PID 1) → banner → /bin/hello → mehmet# prompt
```

The only difference between the live and the installed system is where `/` is:

| | Live (ISO) | Installed (disk) |
|---|---|---|
| `/` is | an initramfs in memory | an ext4 partition |
| Files after a restart | gone | kept |
| `initrd` line in GRUB | yes | no |

---

## Part 2: Build the finished system

Do this first, so that you know what you are aiming for. You need Ubuntu, about 3 GB of free disk space and an internet connection.

**1. Install the tools.**

```bash
sudo apt install -y build-essential nasm qemu-system-x86 grub-common grub-pc-bin xorriso mtools bc bison flex libssl-dev libelf-dev dwarves cpio curl git
```

**2. Get the project.**

```bash
git clone https://github.com/rabbicse/mehmet-linux.git
```

```bash
cd mehmet-linux
```

**3. Make the scripts executable.** Some scripts in the repository are stored without this permission. If you skip this step, `make iso` stops with `Permission denied`. The first command tells Git to ignore the change, so that you can still switch between versions later.

```bash
git config core.fileMode false
```

```bash
chmod +x scripts/*.sh
```

**4. See what `make` can do.** Every step in this project is a `make` command.

```bash
make help
```

**5. Download the kernel source.** The script also compares its checksum with the one on kernel.org.

```bash
make kernel-source
```

**6. Configure and compile the kernel.**

```bash
make kernel-config
```

```bash
make kernel
```

**7. Build the ISO.** This also compiles `/init`, `/bin/hello` and the installer.

```bash
make iso
```

**8. Start it.**

```bash
make lesson3
```

A menu appears, then a large `MEHMET LINUX` banner, and then the prompt `mehmet#`. Type `help` to see the commands, and `poweroff` to stop.

**9. Install it on an empty virtual disk.**

```bash
make install-run
```

At the prompt, type `install vda`. When it says `Done!`, type `poweroff`. Now start the disk alone, without the ISO:

```bash
make hdd-run
```

The `Root` line now shows `/dev/vda1, ext4`, and `files are kept (boot #1)`.

> `install vda` erases the disk `vda`. Inside QEMU, that is only the file `build/hdd.img`, so your own disk is safe.

---

## Part 3: Where everything is

| Path | What it is |
|---|---|
| `Makefile` | Every build step. Start here when you wonder how something is made. |
| `bootloader/lesson1/boot.asm` | The 512-byte boot sector |
| `bootloader/lesson2/` | The two-stage bootloader |
| `kernel/mehmet.config` | The kernel options that were switched on, with reasons |
| `applications/init/init.c` | PID 1: consoles, information screen, shell, power off |
| `applications/hello/hello.c` | A separate small program that `/init` starts |
| `applications/installer/install.c` | The `install` command |
| `rootfs/initramfs.list` | The list of files in the live system |
| `iso/grub.cfg`, `iso/grub-installed.cfg` | Boot menus for the ISO and for the installed disk |
| `iso/theme/` | Background picture and layout of the menu |
| `scripts/` | Kernel download, installer files, virtual machines, tests |
| `sources/`, `build/` | Downloaded and generated files. Git ignores both. |

Source files and generated files never mix. You can delete `build/` at any time, but then you must compile the kernel again.

---

## Part 4: How it was built, stage by stage

The Git history shows the order of the work, so you can go back to any stage and run it. Stages 1 to 5 came in one first commit. Their order here is the order of the project's own lessons.

To visit a stage, check out its commit. For example:

```bash
git checkout 4d2dc75
```

Git has replaced the scripts, so make them executable again:

```bash
chmod +x scripts/*.sh
```

Then build it. Always run all three commands after changing commits, because `make iso` alone does not notice that the kernel options have changed:

```bash
make kernel-config
```

```bash
make kernel
```

```bash
make iso
```

To return to the finished version, use the next command. Then run `chmod` and the three `make` commands again.

```bash
git checkout main
```

| Stage | Result | Commit |
|---|---|---|
| 1 | A boot sector prints a message | `4d2dc75` |
| 2 | A bootloader reaches 64-bit mode | `4d2dc75` |
| 3 | A very small kernel | `4d2dc75` |
| 4 | `/init` in an initramfs | `4d2dc75` |
| 5 | A bootable ISO | `4d2dc75` |
| 6 | Output on the screen and the serial port | `ae7aa0d` |
| 7 | A second program, a shell, power off | `03861ce`, `133a737` |
| 8 | A name, an information screen, a quiet start | `68fa210` |
| 9 | One image for CD, USB and disk | `cf70890`, `2973317` |
| 10 | A disk image with a partition, and a graphical menu | `0471c1a` |
| 11 | A real installer | `618c4ec` |

### Stage 1: A boot sector

**Goal:** run your own code with no operating system.

**File:** `bootloader/lesson1/boot.asm`

The BIOS reads the first 512 bytes of a disk to address `0x7C00` and jumps there. The program does four things:

1. It sets the segment registers to 0, puts the stack below `0x7C00`, and jumps to `0x0000:main` so that `CS` is 0 too.
2. It sets up the serial port by writing to its I/O ports, starting at `0x3F8`.
3. It prints each letter twice: on the screen with BIOS `int 0x10`, and on the serial port.
4. It stops the CPU with `cli` and `hlt`.

The last lines fill the sector and add the signature that the BIOS looks for:

```nasm
times 510-($-$$) db 0       ; pad to 510 bytes
dw 0xAA55                   ; boot signature (bytes 55 AA)
```

**The important idea** is the serial port. Everything in this project also prints there, so a script can read the output and check it.

**Run it:**

```bash
make lesson1
```

### Stage 2: A bootloader that reaches 64-bit mode

**Goal:** load more code than 512 bytes, and switch the CPU from 16-bit to 64-bit mode.

**Files:** `stage1.asm`, `stage2.asm` and `io16.asm` (shared print code) in `bootloader/lesson2/`

**Stage 1** reads eight sectors with BIOS `int 0x13`, function `0x02`. It puts them at `0x7E00`, right behind itself, and jumps there. If a read fails, it tries again, up to three times.

**Stage 2** then climbs through the CPU modes:

| Step | What it does |
|---|---|
| Enable A20 | Allows access to memory above 1 MB, through port `0x92` |
| Load the GDT, set bit 0 of `CR0`, far jump | Enters 32-bit protected mode |
| Ask `CPUID` | Checks that the CPU has a 64-bit mode |
| Build three page tables at `0x1000`, `0x2000`, `0x3000` | Maps the first 1 GB, using 2 MB pages |
| Set `CR3`, `CR4.PAE`, `EFER.LME`, `CR0.PG`, far jump | Enters 64-bit long mode |

In 64-bit mode there is no BIOS to help. The program writes letters directly to the screen memory at `0xB8000`.

The Makefile joins the two parts into one disk image: `cat stage1.bin stage2.bin`, then `truncate` to 1 MB.

**Run it:**

```bash
make lesson2
```

This bootloader ends here. It says "Next: load a real Linux kernel", but from the next stage on, GRUB does that job.

### Stage 3: A very small kernel

**Goal:** compile a Linux kernel that contains only what the system needs.

**Files:** `scripts/get-kernel.sh`, `kernel/mehmet.config`

Most guides start with a normal configuration. This project starts with `tinyconfig`, the smallest one Linux offers. That kernel can't print, open a program or read a disk. Then `mehmet.config` switches on one ability at a time:

| Options | The kernel can now |
|---|---|
| `64BIT` | run in 64-bit mode |
| `PRINTK`, `TTY`, `SERIAL_8250_CONSOLE`, `VGA_CONSOLE` | print messages |
| `BINFMT_ELF` | run programs |
| `BLK_DEV_INITRD`, `RD_GZIP` | unpack an initramfs |
| `PROC_FS`, `SYSFS`, `DEVTMPFS` | show `/proc`, `/sys` and `/dev` |

`make kernel-config` runs three commands. It creates the `tinyconfig`, merges our short list into it with the kernel's own `merge_config.sh`, and lets `olddefconfig` fill in everything else.

The kernel is compiled outside its source folder, with `O=build/kernel`, so `sources/` stays unchanged.

**The result:** the kernel of the first commit is 1.1 MB. It grew to 1.4 MB when power off was added, and to 1.8 MB with the disk drivers. The finished configuration has 663 options switched on, most of them chosen by the kernel itself because others need them. The kernel in the Tiny Linux course, made with `defconfig`, is about 15 MB.

### Stage 4: `/init` and the initramfs

**Goal:** give the kernel a first program.

**Files:** `applications/init/init.c`, `rootfs/initramfs.list`

The first `/init` was short. It printed a welcome message and its process ID, mounted `/proc`, `/sys` and `/dev`, showed some lines from `/proc`, and then slept forever, because PID 1 must never exit.

It is compiled with `gcc -static`, because the system has no shared libraries.

The file list had only five lines:

```text
dir     /dev          0755 0 0
nod     /dev/console  0600 0 0 c 5 1
dir     /proc         0555 0 0
dir     /sys          0555 0 0
file    /init         build/init 0755 0 0
```

`gen_init_cpio`, a small tool from the kernel source, turns this list into an archive, and `gzip` compresses it. The tool can add the device `/dev/console` without `sudo`.

**Run it** without GRUB, which is the quickest way to test a change:

```bash
make lesson3-direct
```

Press `Ctrl+A`, let go, then press `X` to stop QEMU.

### Stage 5: A bootable ISO

**Goal:** start the system without QEMU's help.

**File:** `iso/grub.cfg`

The Makefile copies the kernel, the initramfs and the menu into a folder, and `grub-mkrescue` turns that folder into an ISO. This is the heart of the first menu:

```text
menuentry "Mehmet Linux 0.1 (screen + serial console)" {
    linux  /boot/vmlinuz console=tty0 console=ttyS0,115200
    initrd /boot/initramfs.cpio.gz
}
```

At this point the first commit was complete: a PC could start from the ISO and show a message.

### Stage 6: Output on the screen and the serial port

**The problem:** in a virtual machine window, the kernel messages appeared, but the welcome message did not.

**The reason:** the kernel prints to every `console=` on its command line, but `/dev/console`, where `printf` goes, is only the **last** one. Here, that is the serial port.

**The fix** in `init.c`: after mounting `/dev`, open both devices and write everything to both. A small function named `say()` replaced `printf`:

```c
const char *devs[] = { "/dev/tty0", "/dev/ttyS0" };
```

The commit before this one also made QEMU use KVM when it is available, and added a VMware virtual machine.

### Stage 7: A second program, a shell and power off

**Goal:** make the system usable.

**Files:** `applications/hello/hello.c`, `applications/init/init.c`, `kernel/mehmet.config`

**A second program.** `/init` starts `/bin/hello` in the same way that every shell starts a command:

1. `pipe()` makes a channel for the program's output.
2. `fork()` makes a copy of `/init`.
3. The copy connects its output to the pipe and calls `execve()`. Now it is `hello`.
4. The original reads the pipe, prints the text on both consoles, and collects the exit status with `waitpid()`.

**A shell.** An endless loop waits with `poll()` for a line from either console, compares it with the known commands, and prints the prompt again. It is part of `/init`, not a separate program.

**Power off and restart.** Linux never switches off by itself. PID 1 must ask, with the `reboot()` system call. This needed new kernel options: `PCI`, `ACPI`, `ACPI_BUTTON` and `INPUT_EVDEV`. `/init` also handles two other events:

- **`Ctrl+Alt+Del`:** after `reboot(RB_DISABLE_CAD)`, the kernel sends the signal `SIGINT` to PID 1 instead of restarting at once.
- **The power button:** it appears as a file in `/dev/input/`, and `/init` reads the key press from it.

**A lesson from the next commit:** the automatic test typed `poweroff` after a fixed delay. Sometimes the system wasn't ready, and it received only `roff`. The test now waits for the prompt before it types.

### Stage 8: A name, an information screen and a quiet start

**Goal:** make it look like its own system.

- `rootfs/etc/os-release` and `rootfs/etc/hostname` give it a name. Every Linux distribution has these files.
- `CONFIG_LOCALVERSION="-mehmet"` makes the kernel version `7.3.9-mehmet`.
- `KBUILD_BUILD_USER` and `KBUILD_BUILD_HOST` in the Makefile set who built the kernel.
- The information screen collects its values from `uname()`, `sysinfo()`, and files such as `/proc/cpuinfo`.
- `quiet` in the GRUB menu hides most kernel messages. The new `dmesg` command shows them again.

### Stage 9: One image for CD, USB and disk

**The problem:** the "New VM" window in virt-manager treats an ISO as an installation disc, and removes it after the first start. The next restart then found nothing to boot.

**The first fix** was `scripts/vm.sh`, which creates the virtual machine so that the image stays connected:

```bash
make vm
```

This one needs `virt-manager` and `libvirt-daemon-system`, and your user must be in the `libvirt` group.

**The second step** used a feature that was already there. The file from `grub-mkrescue` is a **hybrid image**: it has a boot sector like a disk, and also the boot record of a CD. So all commands now connect it as a disk, and the tests start it as a USB stick too.

### Stage 10: A partition and a graphical menu

**Goal:** start from a normal hard disk.

This version built a finished disk image on your computer with a script, `make-disk.sh`:

1. Make an empty 64 MB file.
2. Add a partition table with `sfdisk`. The partition starts at sector 2048.
3. Create an ext4 filesystem with `mke2fs -d`, which fills it from a folder without `sudo`.
4. Write GRUB's `boot.img` into the first 440 bytes, and `core.img` into the sectors after it.

GRUB is split into two parts for the same reason as the bootloader in Stage 2: one sector is too small. The free space before sector 2048 is where `core.img` fits.

This commit also added the background picture, drawn by `scripts/make-splash.py`, and the large banner in `/init`. One line in the menu is easy to miss:

```text
set gfxpayload=text
```

It switches the screen back to text mode before Linux starts. The kernel has only a text driver, so without it the screen would stay black.

To try this version, check out `0471c1a`, build it, and run these two commands. They don't exist in the finished version.

```bash
make disk
```

```bash
make disk-run
```

At this stage, the partition held only GRUB, the kernel and the initramfs. The running system was still in memory, so files were still lost.

### Stage 11: A real installer

**Goal:** start from the ISO, type one command, and get a system that keeps its files.

**Files:** `applications/installer/install.c`, `scripts/make-install-files.sh`, `iso/grub-installed.cfg`

**On your computer,** `make-install-files.sh` replaced `make-disk.sh`. It prepares three files and puts them in the ISO: `rootfs.img` (a small ext4 filesystem with the whole system), `boot.img` and `core.img`.

**In the live system,** `install vda` does six steps:

| Step | What happens | How |
|---|---|---|
| 1 | Find the ISO | Try to mount every disk as `iso9660`, and look for `rootfs.img` |
| 2 | Prepare the first sector | Fill 512 bytes: GRUB code, disk ID, one partition, `55 AA` |
| 3 | Write GRUB | `core.img` from sector 1, then the first sector |
| 4 | Make `/dev/vda1` appear | Ask the kernel to read the partition table again (`BLKRRPART`) |
| 5 | Copy the system | Write `rootfs.img` to the partition |
| 6 | Use the whole disk | Mount it, and ask ext4 to grow (`EXT4_IOC_RESIZE_FS`) |

There is no special function for disks. `/dev/vda` is a file, and writing to its first byte writes to the first sector.

**The kernel** needed drivers for this: `VIRTIO_BLK` for virtual disks, `SATA_AHCI` and `ATA_PIIX` for normal ones, plus `MSDOS_PARTITION`, `EXT4_FS` and `ISO9660_FS`.

**The installed menu** has no `initrd` line. All the drivers are inside the kernel, so it can open the partition by itself:

```text
linux /boot/vmlinuz root=PARTUUID=$partuuid rw rootwait init=/init console=tty0 console=ttyS0,115200 quiet
```

`PARTUUID` is the ID of the partition. It stays the same, even if the disk is called `sda` on one computer and `vda` on another.

**`/init` is the same program in both systems.** It asks with `statfs("/")` whether `/` is ext4. If it is, it counts the starts in `/etc/boot-count`. Before switching off, it makes `/` read-only, so the filesystem is clean the next time. New commands, such as `ls`, `cat`, `echo`, `df` and `install`, came in this commit too.

**The ISO menu** also looks for an installed system. If it finds one, it offers that first.

---

## Part 5: How it is tested

```bash
make test
```

This starts every stage in QEMU without a window, and reads the serial port:

| Script | What it checks |
|---|---|
| `test-boot.sh` | An expected sentence appears. It is used for both assembly lessons, and for the ISO as a disk and as a USB stick. |
| `test-poweroff.sh` | Typing `poweroff` really ends QEMU. |
| `test-install.sh` | Install, start without the ISO, write a file, restart, and find the file again. |

Build the ISO first. Otherwise the Linux tests are skipped.

The finished version passes all nine checks:

```text
PASS: "Hello from Mehmet Linux!"
PASS: "CPU is now in 64-bit long mode"
PASS: "Welcome to Mehmet's World!"
PASS: "Welcome to Mehmet's World!"
PASS: "poweroff" switched the machine off
PASS: installed from the live ISO onto an empty disk
PASS: disk boots without the ISO, / is ext4 on /dev/vda1
PASS: files survive a reboot (boot #2, /root/test.txt kept)
PASS: with the ISO still in, its menu boots the installed disk (boot #3)
```

---

## Part 6: How it differs from Tiny Linux

| | Mehmet Linux | Tiny Linux (this repository) |
|---|---|---|
| Kernel | 7.3.9, from `tinyconfig` | 7.4, from `defconfig` |
| Kernel size | 1.8 MB | about 15 MB |
| Shell | Written in C, inside `/init` | BusyBox, with hundreds of commands |
| Start command | `make` | Short scripts, and commands you type yourself |
| Own bootloader | Stops in 64-bit mode | Also starts Linux, in Episode 9 |
| Hard disk | Installs itself and keeps files | Everything is in memory |
| Automatic tests | `make test` | None |

**Which one first?** Tiny Linux explains more and does less at a time, so start there. Then use Mehmet Linux to learn about small kernels, writing a shell, and installing to a disk.

Good ideas to bring to Tiny Linux are an installer, a `tinyconfig` kernel, and a test script.

---

## Part 7: Limits and small mistakes

**Limits**

- It starts only on PCs with BIOS, or with Legacy/CSM mode switched on. There is no UEFI support.
- The shell knows only its own commands. It can't start other programs by name.
- There are no users, no network and no passwords.

**Things in the repository that may confuse you**

- Four scripts that `make` runs are not marked as executable: `make-install-files.sh`, `test-install.sh`, `test-poweroff.sh` and `vm.sh`. That is why Part 2 uses `chmod`.
- `docs/Mehmet_Linux_Complete_Beginner_Guide.md` was uploaded later, and describes a different project layout and Linux 7.4. For this code, read the lessons `00` to `04` in `docs/`.
- In `kernel/mehmet.config`, two comments don't match their options. `MULTIUSER` is about users and groups, not the kernel command line. `PROC_SYSCTL` adds `/proc/sys`, and has nothing to do with ELF information.
- The same file mentions `docs/lesson3.md`. The real name is `docs/03-linux-kernel.md`.
- After you change `mehmet.config`, run `make kernel-config` and `make kernel` yourself. `make iso` uses the old kernel if there is one.

---

## Build it again from an empty folder

If you want to write it yourself instead of cloning it, this is a good order. Test after each line before you go on.

1. `boot.asm`, and a Makefile with one target.
2. `stage1.asm` and `stage2.asm`. Reach 32-bit mode first, then 64-bit mode.
3. `mehmet.config` with the options from Stage 3.
4. A short `init.c` and `initramfs.list`. Start them with QEMU's `-kernel` option.
5. `grub.cfg` and the ISO.
6. `test-boot.sh`. From here on, let it check every change.
7. `hello.c`, then the shell loop, then `poweroff`.
8. The information screen.
9. Disk and ext4 drivers in the kernel, then the installer.

The complete code for each step is in the [Mehmet Linux repository](https://github.com/rabbicse/mehmet-linux).
