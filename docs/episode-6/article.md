# Write the very first program your Linux runs

*Build your own Linux from scratch, Episode 6: PID 1 in about 25 lines of C*

Every program on a Linux computer was started by another program. Your browser was started by your desktop. Your desktop was started by something else. Follow the chain back far enough, and you always reach the same place: process number 1.

Nobody else starts that one. The kernel does it, by itself, as the last step of booting.

On Ubuntu, process 1 is a large program called `systemd`. Today we replace it with a small one, and you will write it.

![The virtual PC showing "Welcome to Tiny Linux!" and "I am PID 1"](boot-screen.png)

You need your compiled kernel from [Episode 5](https://github.com/rabbicse/tiny-linux#episode-5-compile-the-linux-kernel). It started, looked for a program to run, found nothing, and crashed. Let's give it what it was looking for.

## The one rule

Each running program has a number called its **process ID**, or **PID**. The first program gets number 1.

PID 1 has one rule: **it must never exit.** Other programs come and go, but if PID 1 ends, the kernel has nothing left to work for, and it panics. We will break this rule later, just to watch.

## How do we give the kernel a file?

Our program will be on your computer's disk. The kernel inside the virtual PC can't see that disk.

So we pack the program into an archive, a bit like a zip file. QEMU hands it to the kernel, and the kernel unpacks it into memory and uses it as its first filesystem. This is called an **initramfs**. If there is a file named `/init` in it, the kernel runs that file as PID 1.

So the plan is:

1. Write the program.
2. List what goes into the archive.
3. Compile, pack and boot.

## Step 1: Write the program

```
cd ~/my-linux
```

```
vim init/init.c
```

Press `i` and enter this:

```
#include <stdio.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <unistd.h>

int main(void)
{
    /* Ask the kernel to fill in these special folders. */
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);

    struct utsname u;
    uname(&u);

    printf("\n");
    printf("==============================\n");
    printf("    Welcome to Tiny Linux!\n");
    printf("==============================\n");
    printf("Kernel: %s %s (%s)\n", u.sysname, u.release, u.machine);
    printf("I am PID %d\n", getpid());

    /* PID 1 must never exit. */
    for (;;)
        pause();
}
```

Save and quit with `Esc`, `:wq` and `Enter`.

This is normal C. It prints a message with `printf`, just like your first C program did. Only two parts are unusual.

**`mount`** attaches a filesystem to a folder. The three here are not on any disk. The kernel makes up their contents at the moment you read them:

- `/proc` shows running programs and system information.
- `/sys` shows devices and drivers.
- `/dev` holds the files that represent devices.

**`for (;;) pause();`** is how we follow the one rule. It sleeps forever, without using the CPU.

## Step 2: List what goes in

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

Each line is one item. There are three empty folders, one device and one file.

The numbers are the permissions, the owner and the group. `0 0` means that everything belongs to root.

Look at the last line. The first path, `/init`, is the name inside your new Linux. The second one, `build/init`, is where to find the file on your computer.

And `/dev/console` is the device that our `printf` messages go to. The kernel opens it before our program starts, so it has to be in the archive already.

## Step 3: Compile, pack and boot

Run these one at a time. First, compile:

```
gcc -static -O2 -o build/init init/init.c
```

No output means it worked. Check the result:

```
file build/init
```

The answer must include `statically linked`. You will see why in a moment.

Now pack the archive, with the small tool we copied from the kernel source in Episode 5:

```
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz
```

If you get `No such file or directory`, the tool is not in your `build` folder yet. Copy it, and run the command above again:

```
cp ~/kernel-src/linux-7.4/scripts/gen_init_cpio build/
```

And boot. This is one command on two lines:

```
qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

There is one new thing in it: `-initrd` gives the archive to the kernel.

The kernel's own messages scroll past first, as in Episode 5. But this time they don't end in a panic:

```
==============================
    Welcome to Tiny Linux!
==============================
Kernel: Linux 7.4.0-tiny (x86_64)
I am PID 1
```

**I am PID 1.** On your own computer, a program you write can never say that. Here, yours is in charge.

It waits forever, so press `Ctrl+C` to stop QEMU.

## Step 4: Let a script do it

After every change, you have to compile, pack and boot again. Let's put that in one file:

```
vim scripts/run-linux.sh
```

```
#!/usr/bin/env bash
# Build /init and the initramfs, then boot them with the kernel.
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

From now on, this is all you need:

```
bash scripts/run-linux.sh
```

## Now explore, and break it

After each experiment, put the code back as it was. If you want fewer kernel messages on the screen, add the word `quiet` after `console=ttyS0` in the script.

**Ask the kernel a question.** Add this to `init.c`, just below the line that prints the PID:

```
    char line[64];
    FILE *f = fopen("/proc/uptime", "r");
    if (f && fgets(line, sizeof line, f))
        printf("Uptime: %s", line);
```

You will see something like `Uptime: 2.41 1.52`. The first number is how many seconds the system has been running. We read it like a normal file, but there is no such file on any disk. The kernel wrote the answer while we were reading.

Now delete the line that mounts `/proc`, and run it again. The uptime is gone, because `/proc` is only an empty folder now.

**Break the one rule.** Delete the two lines of the `for` loop. The program prints its message, reaches the end, and exits:

```
Kernel panic - not syncing: Attempted to kill init! exitcode=0x00000000
```

Exit code 0 means success. Our program did nothing wrong. It just wasn't allowed to leave.

**Remove `-static`.** Delete that word from the script and run it:

```
Failed to execute /init (error -2)
Kernel panic - not syncing: No working init found.
```

Error 2 means "no such file". But `/init` is there, so what is missing?

Normally, a C program doesn't contain `printf`. It loads it from a shared library when it starts, and Ubuntu has that library ready. Our system has only what is in our list, and the library isn't on it. `-static` copies everything the program needs into the program itself.

## What's next

You now have a Linux system with one program, and you wrote it. It says hello, and then it sleeps forever.

That's a little lonely. In Episode 7, we give it a **shell**, so that you can type commands like `ls` and `ps` inside your own Linux. We will also use the two system calls behind almost every program that has ever started on Linux: `fork` and `exec`.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

What does your PID 1 say when it starts? Share your welcome message in the comments.
