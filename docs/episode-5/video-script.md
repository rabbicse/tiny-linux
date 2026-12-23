# Episode 5 video script: Compile the Linux kernel

**Title:** I Compiled Linux and It Crashed (On Purpose) | Build Your Own Linux #5

**Thumbnail:** the `Kernel panic` screen, with "THIS IS GOOD"

**Viewer:** a student who finished Episode 4, or a new viewer who has only done the Episode 0 setup

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Do the whole episode once before you record, so you know how long your computer needs to compile.
- Have at least 5 GB free, and a good internet connection for the download.
- To record a real first build, start without the `~/kernel-src/linux-7.4` folder. If you already have one, rename it instead of deleting it.
- Record the whole compile, and speed it up in editing. Show the real time on screen.
- The boot messages contain your username and computer name. Blur them if you don't want to show them.
- Make the terminal font large, at least 18 pt.
- Prepare two graphics: a kernel between "programs" and "hardware", and the panic message split into five pieces.

---

## 1. Hook

**SHOW:** The boot messages fly past, and stop at `Kernel panic`. Hold for one second.

**SAY:**
This is a Linux kernel crashing. And in this video, it's exactly what we want.

Because this isn't just any kernel. It's one we compiled ourselves, from the source code. By the end, you'll have one too, and you'll know why it crashed.

## 2. What a kernel does

**SHOW:** The kernel graphic. Programs above, the kernel in the middle, and memory, disk and keyboard below.

**SAY:**
Welcome to episode five of Build Your Own Linux. Last time, our bootloader brought the CPU into 64-bit mode. But then we had nothing. No files, no keyboard, no programs.

All of that is the job of the kernel. It's the core of an operating system. It shares out the memory, runs programs, and talks to devices.

Writing a complete one takes many people many years. But Linux is free for anyone to read, change and compile. So let's do that.

And if you skipped the bootloader episodes, you can join us here. You only need the setup from episode zero.

## 3. Install the tools

**SHOW:** Type:

```
sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev \
  cpio xz-utils curl file
```

```
df -h ~
```

**SAY:**
First, the tools for building a kernel: a compiler, and some helpers.

Then check your free space. Look at the column called Avail. You need at least five gigabytes.

## 4. Download Linux

**SHOW:** Type each command, and wait for it to finish. Cut the download short in editing.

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

**SAY:**
Now we download Linux, from its official website. We're using version seven point four. Please use the same one, so your screen matches mine.

We keep it outside our project folder, because it's big.

**SHOW:** Run `ls`. Highlight `mm`, `fs` and `drivers`.

**SAY:**
And here it is. This is Linux. M-M is memory. F-S is filesystems. And drivers is for devices. You can open any of these files and read them.

## 5. Choose the options

**SHOW:** Type:

```
make x86_64_defconfig
```

**SAY:**
The kernel has thousands of options, because it runs on everything from tiny boards to supercomputers. We don't want to choose them one by one. So we start with the standard set for a 64-bit PC.

**SHOW:** Type each command:

```
scripts/config --enable BLK_DEV_INITRD
```

```
scripts/config --enable DEVTMPFS
```

```
scripts/config --enable SERIAL_8250_CONSOLE
```

**SAY:**
Then we make sure three things are on. The first lets the kernel load our files from memory. We'll need that next time. The second creates the device files. And the third sends the kernel's messages to our terminal.

**SHOW:** Type:

```
scripts/config --set-str LOCALVERSION "-tiny"
```

```
make olddefconfig
```

**SAY:**
And this is the fun one. We give our kernel its own name: tiny.

The last command checks our choices, and fills in everything else.

## 6. Compile it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
make -j"$(nproc)" bzImage
```

**SAY:**
Ready? This one command compiles Linux. The J part tells it to use all your CPU cores.

**SHOW:** The compile, sped up, with a clock showing the real time.

**SAY:**
Now go and make some tea. It can take a few minutes, or up to an hour. It depends on your computer.

If it stops with an error, don't panic. That's the kernel's job. Read the last twenty lines. Usually, a package is missing. Install it, run the same command again, and it continues from where it stopped.

**SHOW:** Zoom in on `Kernel: arch/x86/boot/bzImage is ready`.

**SAY:**
And there it is. B-Z-image is ready. That's our kernel, in one compressed file.

## 7. Copy it to the project

**SHOW:** Type each command:

```
cp arch/x86/boot/bzImage ~/my-linux/build/
```

```
cp scripts/gen_init_cpio ~/my-linux/build/
```

```
cd ~/my-linux
```

```
ls build
```

**SAY:**
We copy the kernel into our project. And we copy one small tool as well. Don't skip that one, because we need it in the next episode.

Then we go back to our project, and check that both files are there.

## 8. Boot it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
qemu-system-x86_64 -m 512M -kernel build/bzImage \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

**SAY:**
Now, let's start our own kernel. QEMU loads it for us with the kernel option, so we don't need a bootloader today. In episode eight, we'll use a real one.

Console T-T-Y-S-zero sends the messages to this terminal. And panic equals one means: if you crash, restart after one second.

Here we go.

**SHOW:** The messages fly past and the panic appears. Stay silent for two seconds.

**SAY:**
Kernel panic! We did it!

## 9. Read the panic

**SHOW:** The panic message graphic. Highlight each piece as you explain it.

```
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
```

**SAY:**
Let's read this together, because it looks scarier than it is.

Kernel panic: the kernel has a problem it can't recover from. Not syncing: it won't try to save data to a disk first. V-F-S: that's the part that handles files.

Unable to mount root F-S: it couldn't open the root filesystem. That's the slash folder you know from Ubuntu. And unknown block, zero, zero: it had no disk to look on.

So our kernel did all of its own work. Then it looked for programs, and we never gave it any. It isn't broken. It's just alone.

## 10. Explore, and break it

**SHOW:** Run the boot command again with ` | tee build/boot.log` at the end. Then type:

```
grep "Linux version" build/boot.log
```

**SAY:**
Let's run it again, and save the messages in a file. Now we can search them.

Look at this line. Seven point four, tiny. And next to it is the name of the person who built it. That's you.

**SHOW:** Run the boot command with `-m 32M`. Nothing appears. Wait three seconds, then press `Ctrl+C`.

**SAY:**
And what if we give it only thirty-two megabytes of memory?

Nothing. Not even an error. The kernel doesn't fit, so it can't even tell us what's wrong. Control C gets us out.

## 11. Next episode

**SHOW:** The kernel graphic again. The "programs" box is empty, with a question mark.

**SAY:**
So now we have a real Linux kernel, and it's waiting for one thing: a program to run.

In the next episode, we write that program ourselves, in C. It'll be process number one, the very first program on our system.

Your homework: name the kernel after yourself. Change tiny to your own name, and compile it again. It's much faster the second time. Just change it back before the next episode.

And tell me in the comments: how long did your computer need to compile Linux?

The written version and the full course are in the description. Subscribe, and I'll see you in episode six!

---

## YouTube description

```
We download the source code of Linux, compile it, and boot our own kernel. Then it crashes, and that's exactly what we want. This is Episode 5 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What a kernel does
- How to download, configure and compile Linux
- How to boot your own kernel in QEMU
- How to read a kernel panic

New here? Start with the setup: [ADD EPISODE 1 VIDEO LINK]
Watch Episode 4: [ADD EPISODE 4 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
What a kernel does
Installing the tools
Downloading Linux
Choosing the options
Compiling
Copying the kernel
First boot
Reading the kernel panic
Breaking it on purpose
Next episode

#linux #kernel #programming
```
