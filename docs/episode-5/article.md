# Compile Linux, watch it crash, and celebrate

*Build your own Linux from scratch, Episode 5: compiling the real Linux kernel*

Today you will download the source code of Linux, turn it into a kernel with your own two hands, and start it.

About two seconds later, it will crash.

That crash is our goal. When you see it, you will know that your kernel started, found its hardware, and got all the way to the last step before running a program. By the end of this article, you will be able to read the error and explain exactly what is missing.

![A virtual PC screen showing the message "Kernel panic - not syncing: VFS: Unable to mount root fs"](boot-screen.png)

In [Episode 4](https://github.com/rabbicse/tiny-linux#episode-4-enter-64-bit-mode), our bootloader brought the CPU into 64-bit mode. If you skipped the bootloader episodes, you can still join here. You only need the tools and the project folder from [Episode 0](https://github.com/rabbicse/tiny-linux#episode-0-set-up-your-workshop).

## What a kernel does

At the end of Episode 4, we had a CPU in 64-bit mode and nothing else. No keyboard, no files, no programs.

Providing all that is the job of a **kernel**. It is the core of an operating system. It shares out the memory, runs programs, and talks to the devices.

Writing a complete one takes many people many years. Luckily, Linux is free for everyone to read, change and compile. So from here on, we use the real thing.

We use version **7.4**, so that your screen matches mine.

## Step 1: Install the tools

Run each box as one command, and wait for it to finish before the next.

```
sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev \
  cpio xz-utils curl file
```

You also need at least 5 GB of free space. Look at the `Avail` column:

```
df -h ~
```

## Step 2: Download Linux

The kernel gets its own folder, outside our project, because it is so big:

```
mkdir -p ~/kernel-src
```

```
cd ~/kernel-src
```

```
curl -fLO https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.4.tar.xz
```

```
tar -xf linux-7.4.tar.xz
```

```
cd linux-7.4
```

Take a moment to run `ls`. This is the source code of Linux. The folder `mm` is about memory, `fs` is about filesystems, and `drivers` is about devices.

## Step 3: Choose the options

The kernel has thousands of options, because it runs on everything from tiny boards to supercomputers. We don't need to choose them one by one. We start from the standard set for 64-bit PCs:

```
make x86_64_defconfig
```

Now we make sure that three options we need are on:

```
scripts/config --enable BLK_DEV_INITRD
```

```
scripts/config --enable DEVTMPFS
```

```
scripts/config --enable SERIAL_8250_CONSOLE
```

- `BLK_DEV_INITRD` lets the kernel load our files from memory. We need it in the next episode.
- `DEVTMPFS` lets the kernel create the device files in `/dev`.
- `SERIAL_8250_CONSOLE` sends the kernel's messages to our terminal.

And the fun one. We give our kernel its own name:

```
scripts/config --set-str LOCALVERSION "-tiny"
```

Finally, this command checks our choices and fills in anything that is still open:

```
make olddefconfig
```

## Step 4: Compile it

```
make -j"$(nproc)" bzImage
```

The part `-j"$(nproc)"` tells `make` to use all your CPU cores.

Now go and make some tea. This takes anything from several minutes to an hour, depending on your computer. Hundreds of file names will scroll past, and that is normal. You are done when you see this:

```
Kernel: arch/x86/boot/bzImage is ready
```

If it stops with an error, read the last 20 lines. Usually a package is missing. Install it and run the same command again. It continues from where it stopped.

The file `bzImage` is your kernel, compressed into one file of around 15 MB. It unpacks itself in memory when it starts.

Copy it into your project:

```
cp arch/x86/boot/bzImage ~/my-linux/build/
```

Copy one small tool as well. We will use it in Episode 6:

```
cp scripts/gen_init_cpio ~/my-linux/build/
```

Then go back to your project, and check that both files arrived:

```
cd ~/my-linux
```

```
ls build
```

The list must include `bzImage` and `gen_init_cpio`.

## Step 5: Start your kernel

This is one command on two lines, so copy both:

```
qemu-system-x86_64 -m 512M -kernel build/bzImage \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

Hundreds of lines fly past. Near the end is this one:

```
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
```

One second later, QEMU closes and you have your terminal back.

You did it. You compiled Linux, and it ran.

## Why did it crash?

Let's read the message piece by piece:

- **Kernel panic** means that the kernel met a problem it can't recover from, so it stopped.
- **not syncing** means that it won't try to save unwritten data to a disk first.
- **VFS** is the part of the kernel that handles files.
- **Unable to mount root fs** means that it could not open the root filesystem, the one you know as `/`.
- **unknown-block(0,0)** means that it had no disk to look on.

So the kernel did all its own work. Then it looked for a disk with programs on it, and we never gave it one. A kernel alone can't do much. It needs a first program to run.

## What was in that command?

- `-m 512M` gives the virtual PC 512 MB of memory.
- `-kernel` lets QEMU load the kernel itself. Our own bootloader can't load Linux yet, and in Episode 8 we will use a real one, called GRUB.
- `-append` passes options to Linux. `console=ttyS0` prints to the serial port, and `panic=1` restarts one second after a panic.
- `-display none -serial stdio` opens no window and shows the serial port in your terminal. `Ctrl+C` stops QEMU.
- `-no-reboot` closes QEMU when the virtual PC tries to restart.

## Now explore, and break it

**Find your own name.** Run the same command, but save the messages in a file too:

```
qemu-system-x86_64 -m 512M -kernel build/bzImage \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot | tee build/boot.log
```

Now search the file:

```
grep "Linux version" build/boot.log
```

You will see `7.4.0-tiny`, followed by your username, your computer's name and your compiler. Linux records who built it, and this time it was you. (Hide that part if you share a screenshot.)

**Give it more memory.** Search for the memory line:

```
grep "Memory:" build/boot.log
```

Then change `512M` to `1G`, boot again, and compare the numbers.

**Starve it.** Change `512M` to `32M`. You get no messages at all, because the kernel doesn't fit. Press `Ctrl+C` to stop, and put the value back.

**Challenge:** name the kernel after yourself. Change `-tiny` to `-yourname` in Step 3, and repeat from there, but skip `make x86_64_defconfig`. The second build is much faster, because `make` only rebuilds what changed. Change it back to `-tiny` before the next episode, so that your screen still matches mine.

## What's next

You have a real Linux kernel, and it is waiting for one thing: a program to run.

In Episode 6, we write that program ourselves, in C. It will be the very first process on our system, with the number 1. On your Ubuntu computer, that job belongs to `systemd`. On ours, it will belong to you.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

How long did your computer need to compile Linux? Tell me in the comments, with your CPU model.
