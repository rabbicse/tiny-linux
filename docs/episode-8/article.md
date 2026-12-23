# Turn your Linux into one bootable file

*Build your own Linux from scratch, Episode 8: GRUB and a bootable ISO*

When you installed Ubuntu, you probably downloaded one big file with a name ending in `.iso`. You started your computer from it, a menu appeared, and Linux came up.

Today you make a file like that. But the Linux inside it is yours.

It is about 22 MB, it has its own boot menu, and you can send it to a friend.

![A GRUB boot menu with one entry, "Tiny Linux"](boot-screen.png)

You need the finished project from [Episode 7](https://github.com/rabbicse/tiny-linux#episode-7-add-a-shell).

## What is still missing?

So far, we started our Linux like this: `qemu-system-x86_64 -kernel build/bzImage -initrd build/initramfs.gz …`

QEMU was helping us. It took the kernel and the archive from our disk, and put them straight into the memory of the virtual PC. No real PC does that for you.

As you saw in Episode 1, a PC with a BIOS reads one small sector from a disk and jumps to it. Everything after that is the job of a **bootloader**. In Episode 2, you wrote a small one.

Today we use the one that Ubuntu uses, called **GRUB**. It does the same kind of work as your Stage 1 and Stage 2, but it can do much more. It can find files by their names, show a menu, and start a Linux kernel.

So we need three things in one file:

1. GRUB
2. our kernel
3. our archive, with `/init` and BusyBox

That file is called an **ISO**. It is an exact image of a CD, and every virtual machine program can use one as if it were a real disc.

## Step 1: Install the tools

```
sudo apt install -y grub-pc-bin grub-common xorriso mtools
```

This doesn't change how your own computer starts. It only installs the files and tools we need to build the image.

## Step 2: Write the boot menu

```
cd ~/my-linux
```

```
vim rootfs/grub.cfg
```

Press `i` and enter this:

```
set timeout=5
set default=0

menuentry "Tiny Linux" {
    linux  /boot/bzImage console=ttyS0 console=tty0
    initrd /boot/initramfs.gz
}
```

Save and quit with `Esc`, `:wq` and `Enter`.

The first two lines say: wait five seconds, then start entry number 0. GRUB counts from zero, so that is the first one.

Then comes our only entry. You already know everything in it:

- **`linux`** does what `-kernel` and `-append` did in QEMU. It names the kernel, and the options after it are for the kernel.
- **`initrd`** does what `-initrd` did. It names our archive.

There are two `console=` options now. `ttyS0` is the serial port, which we have used since Episode 5. `tty0` is the screen. The kernel sends its messages to both, but our shell appears only on the **last** one. We will test that later.

## Step 3: Write the build script

```
vim scripts/make-iso.sh
```

```
#!/usr/bin/env bash
# Pack the kernel, the initramfs and GRUB into a bootable ISO.
set -e

mkdir -p build/iso/boot/grub
cp build/bzImage build/initramfs.gz build/iso/boot/
cp rootfs/grub.cfg build/iso/boot/grub/

grub-mkrescue -o build/tiny-linux.iso build/iso
```

It makes a folder that looks like the inside of our CD, and copies three files into it: the kernel, the archive and the menu. Then **`grub-mkrescue`** adds GRUB, and turns the folder into an ISO.

## Step 4: Build it

The ISO uses the kernel and the archive that are in your `build` folder now. If you did the last experiment in Episode 7, make sure that you put the line back. Then run `bash scripts/run-linux.sh` once, and switch off with `poweroff -f`. Now your archive is up to date.

Build the ISO:

```
bash scripts/make-iso.sh
```

You will see a lot of output. The last line should end with `completed successfully`. Have a look at your file:

```
ls -lh build/tiny-linux.iso
```

## Step 5: Boot it

```
qemu-system-x86_64 -m 512M -cdrom build/tiny-linux.iso -nic none
```

Look at what is *not* there. There is no `-kernel`, no `-initrd` and no `-append`. QEMU knows nothing about Linux now. It only has a CD in its drive. (`-nic none` removes the network card, because we don't need one.)

A window opens, and there is your menu. Press `Enter`, or wait five seconds. The kernel messages scroll past, and then:

![The kernel messages, the welcome message, and a shell prompt with the output of "ls /"](shell-screen.png)

This time, your shell is in the window and not in the terminal. Click in the window and try `ls /`. If the window keeps your mouse, press `Ctrl+Alt+G` to get it back.

Type `poweroff -f` to switch off.

## Step 6: Try it in another virtual machine

If you have VirtualBox or VMware, you can use the same file there:

1. Create a new virtual machine. Choose **Linux**, then an "other 64-bit" type, with 512 MB of memory. It doesn't need a hard disk.
2. Select `tiny-linux.iso` as its CD/DVD image. It is in your home folder, under `my-linux/build`.
3. Set the firmware type to **BIOS**, not UEFI.
4. Start it.

The third point is important. BIOS and UEFI are two different ways to start a PC, and our ISO contains only the BIOS version of GRUB. Most new computers use UEFI, so don't expect this ISO to start on a new laptop.

## Now explore, and break it

After you change `grub.cfg`, always run `bash scripts/make-iso.sh` again. The menu is inside the ISO, so the old file still has the old menu.

**Look around before Linux starts.** When the menu appears, press `c`. You get a command line, and Linux isn't even running yet. Try these:

```
ls /boot/
```

```
cat /boot/grub/grub.cfg
```

That is GRUB reading files from your CD, by name. Your own bootloader could only read sectors by number. Press `Esc` to go back to the menu.

**Change the entry for one start.** In the menu, press `e`. Move to the end of the `linux` line with the arrow keys, add a space and the word `quiet`, and press `Ctrl+X`. Linux starts with fewer messages. The next time, everything is as it was. This trick also helps on a real Ubuntu computer when it doesn't start.

**Add a second entry.** To keep that change, add this at the end of `grub.cfg`:

```
menuentry "Tiny Linux (quiet)" {
    linux  /boot/bzImage console=ttyS0 console=tty0 quiet
    initrd /boot/initramfs.gz
}
```

Build and boot. Now your menu has a choice in it.

**Forget the archive.** Delete the `initrd` line from the first entry, build, and start that entry:

```
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
```

Do you remember this one? It is the panic from Episode 5. The kernel is fine, but nobody gave it a program to run. Close the window, and put the line back.

**Swap the consoles.** In the first entry, change the order to `console=tty0 console=ttyS0`. Build and boot. The kernel messages appear in the window, and then nothing more happens. It looks broken, but it isn't. Your shell is running, on the serial port, where you can't see it. The last console wins. Change the order back.

## You built a Linux system

Let's look back. In Episode 1, you wrote 512 bytes that printed one line of text. Now you have a boot menu, a kernel that you compiled, a first program that you wrote, and a shell with hundreds of commands. All of it fits in one file.

It is small, and it can't save anything yet. But there is no part of it that you haven't seen from the inside.

## What's next

One question is still open. You wrote a bootloader in Episodes 1 to 4, and today we used somebody else's.

Could yours start Linux too?

Yes, it can. In Episode 9, the bonus episode, we throw GRUB out. Your own code will load the kernel, follow the rules of the Linux boot protocol, and jump.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

What name did you give your Linux in the boot menu? Tell me in the comments.
