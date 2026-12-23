# Episode 8 video script: Make a bootable ISO

**Title:** I Turned My Own Linux Into a Bootable ISO | Build Your Own Linux #8

**Thumbnail:** the GRUB menu with "Tiny Linux", and the words "MY OWN ISO"

**Viewer:** a student who finished Episode 7 and has typed commands in their own Linux

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the project as it was at the end of Episode 7, with `for (;;)` back in `init.c`. If you have already finished this episode, record in a copy of your project folder, without `grub.cfg` and `make-iso.sh`.
- Run `bash scripts/run-linux.sh` once, so that `build/initramfs.gz` is up to date.
- Run `sudo apt install -y grub-pc-bin grub-common xorriso mtools` once before recording.
- For scene 7, install VirtualBox or VMware, and try the ISO there before you record. If it doesn't work for you, leave the scene out.
- Make the terminal and Vim font large, at least 18 pt. Decide where the QEMU window will be, so that it doesn't cover the terminal.
- Keep finished copies of both files in another folder, in case typing goes wrong.
- Prepare a graphic: a CD with three boxes on it, labelled "GRUB", "kernel" and "archive".
- The menu disappears after five seconds. Press an arrow key to stop the countdown while you talk.

---

## 1. Hook

**SHOW:** The GRUB menu with "Tiny Linux" on it. Press `Enter`. The messages scroll past, and the shell appears.

**SAY:**
You've seen a boot menu before. You've probably installed Linux from an ISO file before, too.

But this ISO is mine. My menu, my kernel, my first program. And today, you'll make yours.

## 2. What is missing

**SHOW:** `scripts/run-linux.sh`. Highlight `-kernel`, then `-initrd`.

**SAY:**
Welcome to episode eight of Build Your Own Linux. We have a working system, with a shell. But we've been cheating a little.

Look at our script. QEMU takes the kernel from our disk and puts it straight into memory. No real PC does that. A PC reads one small sector from a disk, and the rest is the job of a bootloader.

**SHOW:** The CD graphic. The three boxes appear one by one.

**SAY:**
We wrote a small bootloader in the first episodes. Today, we use the one that Ubuntu uses, called GRUB. It finds files by name, it shows a menu, and it can start Linux.

So we put three things on one CD: GRUB, our kernel, and our archive. And that CD, as a file, is an ISO.

## 3. Install the tools

**SHOW:** Type:

```
sudo apt install -y grub-pc-bin grub-common xorriso mtools
```

**SAY:**
First, the tools. And don't worry, this doesn't change how your own computer starts. We only need them to build the image.

## 4. Code: the boot menu

**SHOW:** Open the file, press `i` and type:

```
cd ~/my-linux
```

```
vim rootfs/grub.cfg
```

```
set timeout=5
set default=0

menuentry "Tiny Linux" {
    linux  /boot/bzImage console=ttyS0 console=tty0
    initrd /boot/initramfs.gz
}
```

**SAY:**
This is our menu. Wait five seconds, then start entry zero, which is the first one.

And here's the entry. Tiny Linux. Of course, you can write your own name here.

You know these two lines already. Linux is the kernel, with its options. Init R D is our archive. It's what we gave to QEMU before. Now we give it to GRUB.

There are two consoles. T T Y S zero is the serial port, and T T Y zero is the screen. The order matters, and I'll show you why at the end.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 5. Code: the build script

**SHOW:** Type:

```
vim scripts/make-iso.sh
```

```
#!/usr/bin/env bash
set -e

mkdir -p build/iso/boot/grub
cp build/bzImage build/initramfs.gz build/iso/boot/
cp rootfs/grub.cfg build/iso/boot/grub/

grub-mkrescue -o build/tiny-linux.iso build/iso
```

**SAY:**
Now a short script. We make a folder that looks like the inside of our CD. We copy in the kernel, the archive and the menu.

And then one command, grub make rescue, adds GRUB and turns the folder into an ISO.

**SHOW:** Save, quit and type:

```
bash scripts/make-iso.sh
```

```
ls -lh build/tiny-linux.iso
```

**SAY:**
Let's run it. That's a lot of output, but the last line says "completed successfully".

And there's our file. About twenty-two megabytes, for a whole operating system.

## 6. Boot it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
qemu-system-x86_64 -m 512M -cdrom build/tiny-linux.iso -nic none
```

**SAY:**
Look at this command. No kernel, no archive. QEMU only gets a CD. If this works, our Linux really starts by itself.

**SHOW:** The menu appears. Press an arrow key, and stay silent for two seconds.

**SAY:**
There it is. Our own boot menu.

**SHOW:** Press `Enter`. When the prompt appears, type `ls /`.

**SAY:**
And I press Enter. The kernel starts, our program starts, and here's our shell. In the window this time, not in the terminal.

**SHOW:** Type `poweroff -f`.

## 7. Another virtual machine

**SHOW:** Create a virtual machine in VirtualBox or VMware: Linux, other 64-bit, 512 MB, no hard disk. Select the ISO as the CD, check that the firmware is BIOS, and start it.

**SAY:**
Now, this file isn't only for QEMU. Let's try another program. We make a new virtual machine, for Linux, sixty-four bit, and we put our ISO in the CD drive.

One thing is important. The firmware must be BIOS, not UEFI, because we only packed the BIOS version of GRUB. So don't expect this to start on a new laptop.

And there's our menu again. Same file, different machine.

## 8. Explore GRUB

**SHOW:** Boot in QEMU again. In the menu, press `c`, and type:

```
ls /boot/
```

```
cat /boot/grub/grub.cfg
```

**SAY:**
GRUB can do more than you think. Press C, and you get a command line. Linux isn't even running yet!

But we can list files, and read them. That's our menu file. Our own bootloader could only read sectors by their number.

**SHOW:** Press `Esc`, then `e`. Move to the end of the `linux` line, add a space and `quiet`, and press `Ctrl+X`.

**SAY:**
And with E, we can change an entry, just for one start. I'll add the word quiet, and press Control X. Far fewer messages.

Remember this one. It can save you when a real Linux computer doesn't start.

## 9. A second entry

**SHOW:** Add this at the end of `rootfs/grub.cfg`. Build the ISO again, and boot it.

```
menuentry "Tiny Linux (quiet)" {
    linux  /boot/bzImage console=ttyS0 console=tty0 quiet
    initrd /boot/initramfs.gz
}
```

**SAY:**
Let's keep that. We add a second entry, with quiet at the end of the line. Then we build the ISO again. Don't forget that step, because the menu is inside the file.

And now we have a choice.

## 10. Break it

**SHOW:** Delete the `initrd` line from the first entry. Build, boot and start that entry. Highlight `Unable to mount root fs`.

**SAY:**
Time to break it. What if we forget the archive?

Panic! "Unable to mount root F S". That's our old friend from episode five. The kernel is fine, but it has no program to run.

**SHOW:** Put the line back. Change the order to `console=tty0 console=ttyS0`. Build and boot.

**SAY:**
And now the consoles. I'll swap these two.

The messages come... and then, nothing. It looks broken. But our shell is running! It's on the serial port, and we can't see it here. The last console gets the shell.

**SHOW:** Change the order back, build once more, and check that it works.

## 11. Next episode

**SHOW:** The one-line message from Episode 1, then the GRUB menu, then the shell.

**SAY:**
In episode one, we wrote five hundred and twelve bytes that printed one line. And now we have a complete Linux, in one file.

But one thing still bothers me. We wrote our own bootloader, and today, we used somebody else's. Can ours start Linux too?

It can. That's the bonus episode. No GRUB, only our own code, from the first byte to the shell.

Your homework: put your own name in the boot menu, and share a screenshot.

The written version and the full course are in the description. Subscribe, and I'll see you in episode nine!

---

## YouTube description

```
We turn our own Linux into a bootable ISO with a real boot menu. It contains GRUB, the kernel we compiled, and the system we built, all in one file of about 22 MB. This is Episode 8 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What GRUB does, and why a PC needs a bootloader
- How to write a boot menu
- How to build a bootable ISO with grub-mkrescue
- How to use the GRUB command line and editor

The ISO needs a virtual machine with BIOS firmware, not UEFI.
To switch it off, type: poweroff -f

Watch Episode 7 first: [ADD EPISODE 7 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
What is missing
Installing the tools
Writing the boot menu
Building the ISO
First boot from the ISO
Another virtual machine
The GRUB command line
A second menu entry
Breaking it on purpose
Next episode

#linux #grub #operatingsystem
```
