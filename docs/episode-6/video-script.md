# Episode 6 video script: Write the first program Linux runs

**Title:** I Replaced systemd With 25 Lines of C | Build Your Own Linux #6

**Thumbnail:** the welcome message, with "I AM PID 1"

**Viewer:** a student who finished Episode 5 and has seen the kernel panic

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the project as it was at the end of Episode 5. `build/` must contain `bzImage` and `gen_init_cpio`.
- If you have already done Episode 7, record in a copy of your project folder, without `init.c`, `files.txt` and `run-linux.sh`.
- Make the terminal and Vim font large, at least 18 pt.
- Keep finished copies of the three files in another folder, in case typing goes wrong.
- Prepare two graphics: a tree of processes with PID 1 at the top, and an archive going from your computer into the virtual PC.

---

## 1. Hook

**SHOW:** The process tree graphic. Highlight a browser at the bottom, and follow the lines up to PID 1.

**SAY:**
Every program on a Linux computer was started by another program. Follow that chain back, and you always end at the same one. Process number one.

On Ubuntu, that's a huge program called systemd. Today, we replace it with about twenty-five lines of C.

## 2. Where we are

**SHOW:** The kernel panic from Episode 5.

**SAY:**
Welcome to episode six of Build Your Own Linux. Last time, we compiled the Linux kernel. It started, it looked for a program to run, and it crashed, because we didn't have one.

So today we write that program.

When the kernel has finished starting, it runs exactly one program. That one gets the process ID one, so we call it PID one.

And it has one rule. It must never exit. If it does, the kernel panics. We'll break that rule later, of course.

## 3. The archive

**SHOW:** The archive graphic. `build/init` goes into a box, and the box goes into the virtual PC, where it becomes `/init`.

**SAY:**
But there's a problem. Our program will be on our own computer, and the kernel in the virtual PC can't see our disk.

So we pack it into an archive, a bit like a zip file. QEMU gives it to the kernel, and the kernel unpacks it into memory. This is called an initramfs. If the kernel finds a file called init in there, it runs it.

## 4. Code: the program

**SHOW:** Open the file, press `i` and type:

```
cd ~/my-linux
```

```
vim init/init.c
```

```
#include <stdio.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <unistd.h>

int main(void)
{
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);
```

**SAY:**
This is normal C, with a normal main function.

First, we mount three folders. Proc, sys and dev. These aren't on any disk. The kernel makes up what's inside, at the moment you read it. Proc is about running programs. Sys is about devices. And dev holds the device files.

**SHOW:** Keep typing:

```
    struct utsname u;
    uname(&u);

    printf("\n");
    printf("==============================\n");
    printf("    Welcome to Tiny Linux!\n");
    printf("==============================\n");
    printf("Kernel: %s %s (%s)\n", u.sysname, u.release, u.machine);
    printf("I am PID %d\n", getpid());
```

**SAY:**
Then we ask the kernel for its name and version. That's what uname does.

We print a welcome message. You can write anything you like here. It's your system.

And we print our own process ID. Remember this line. It's the best one.

**SHOW:** Type the last part:

```
    for (;;)
        pause();
}
```

**SAY:**
And here's how we follow the rule. We sleep, forever. Pause doesn't use any CPU time, it just waits.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 5. Code: the list

**SHOW:** Type:

```
vim rootfs/files.txt
```

```
dir  /dev          0755 0 0
dir  /proc         0755 0 0
dir  /sys          0755 0 0
nod  /dev/console  0600 0 0 c 5 1
file /init         build/init 0755 0 0
```

**SAY:**
Next, a list of what goes into the archive. Three empty folders. One device, called console. And one file: our program.

In the last line, the first path is the name inside our Linux. The second one is where the file is on our computer.

The console is where our messages go. The kernel opens it before our program starts, so it has to be there from the beginning.

**SHOW:** Save and quit with `:wq`.

## 6. Compile and pack

**SHOW:** Type each command:

```
gcc -static -O2 -o build/init init/init.c
```

```
file build/init
```

**SAY:**
Now we compile it. Don't forget the word static. I'll show you later what happens without it.

No output means it worked. And file tells us that it's statically linked. That's what we want to see.

**SHOW:** Type:

```
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz
```

**SAY:**
Then we pack the archive, with the little tool we copied in the last episode. If it says "no such file or directory", you haven't copied that tool yet. The command for it is in the description.

## 7. Boot it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

**SAY:**
And now we boot. It's the command from last time, with one change. I-N-I-T-R-D gives the archive to the kernel.

Last time, all these messages ended in a panic. Let's see.

**SHOW:** The kernel messages scroll past, and the welcome message appears. Zoom in on `I am PID 1`, and stay silent for two seconds.

**SAY:**
I am PID one.

That's our program, running on our kernel. And there is nothing else on this system. No Ubuntu, no systemd. Just us.

It's waiting forever, so I'll press Control C.

## 8. A script

**SHOW:** Type:

```
vim scripts/run-linux.sh
```

```
#!/usr/bin/env bash
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

**SAY:**
We'll do this many times, so let's put it in a script. Compile, pack, boot. It's the same three commands as before.

**SHOW:** Save, quit and run it:

```
bash scripts/run-linux.sh
```

**SAY:**
One command, and it does everything. Much better.

## 9. Ask the kernel a question

**SHOW:** Add this below the line that prints the PID. Run the script.

```
    char line[64];
    FILE *f = fopen("/proc/uptime", "r");
    if (f && fgets(line, sizeof line, f))
        printf("Uptime: %s", line);
```

**SAY:**
Now let's use one of those special folders. We open proc uptime, like any other file, and print the first line.

And there it is. That's how many seconds our system has been running. There's no such file on any disk. The kernel wrote the answer while we were reading it.

## 10. Break it

**SHOW:** Delete the two lines of the `for` loop. Run the script. The welcome message appears, and then the panic. Highlight `Attempted to kill init!`.

**SAY:**
Now, let's break the rule. I'll delete the loop, so our program just ends.

Welcome to Tiny Linux... and panic! "Attempted to kill init". And look at the exit code. Zero. That means success! Our program did nothing wrong. It just wasn't allowed to leave.

**SHOW:** Put the loop back. Delete `-static` in the script, and run it. Highlight `error -2`.

**SAY:**
And now, without static.

"Failed to execute init, error minus two". That means "no such file". But our file is there! So what's missing?

It's the C library. Normally, a program loads printf from a shared library when it starts. Ubuntu has that library. Our tiny system doesn't. Static puts everything inside our program, so it needs nothing else.

**SHOW:** Put `-static` back, and run the script once more to check that it works.

## 11. Next episode

**SHOW:** The process tree again. Only PID 1 is there, with an empty box below it.

**SAY:**
So now we have a Linux system with one program, and we wrote it. But it's a little lonely.

In the next episode, we add a shell. You'll type real commands, inside your own Linux. And you'll learn how every program on Linux gets started.

Your homework: write your own welcome message. Draw something with letters, if you like. Then share it in the comments.

The written version and the full course are in the description. Subscribe, and I'll see you in episode seven!

---

## YouTube description

```
The first program that Linux runs is called PID 1. On Ubuntu it is systemd. In this video, we write our own in C and boot it on the kernel we compiled. This is Episode 6 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What PID 1 is, and why it must never exit
- What an initramfs is, and how to build one
- What /proc, /sys and /dev are
- Why static linking matters here

If gen_init_cpio is missing, run this in your project folder:
cp ~/kernel-src/linux-7.4/scripts/gen_init_cpio build/

Watch Episode 5 first: [ADD EPISODE 5 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
What PID 1 is
What an initramfs is
Writing the program
Listing the files
Compiling and packing
First boot
A script for everything
Reading from /proc
Breaking it on purpose
Next episode

#linux #cprogramming #kernel
```
