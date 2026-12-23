# Add a shell, and type commands in your own Linux

*Build your own Linux from scratch, Episode 7: fork, exec and BusyBox*

In the last episode, our Linux said hello and then went to sleep forever. It's a complete system, but you can't do anything with it.

Today that changes. By the end of this article, you will type `ls`, `ps` and `cat` inside a Linux that you put together yourself.

You will also learn how programs get started. Every time you run a command in a terminal, the same two steps happen: `fork` and `exec`. We are going to write them by hand.

![The virtual PC showing the welcome message, a prompt, and the output of "ls /" and "uname -a"](boot-screen.png)

You need the finished project from [Episode 6](https://github.com/rabbicse/tiny-linux#episode-6-write-the-first-program-linux-runs).

## What is missing?

Two things.

First, a **shell**. That is the program that shows a prompt, reads what you type, and runs it. On Ubuntu, your shell is usually `bash`.

Second, the commands. `ls` and `cat` are not part of the kernel. They are ordinary programs, and on Ubuntu each one is a separate file.

We could copy them all, one by one. But there is a nicer way, called **BusyBox**. It is one single program that contains a shell and hundreds of commands. Many home routers use it, and so does Alpine Linux.

How can one program be many commands? It looks at the name it was started with. If you start it as `ls`, it lists files. If you start it as `cat`, it prints them.

## How do you start a program?

Our `/init` is PID 1, and PID 1 must never exit. So how can it start a shell and still be there afterwards?

Linux does it in two steps:

1. **`fork`** makes a copy of the running program. Now there are two of them: the parent and the child.
2. **`exec`** replaces a program with a different one. The child does this, and becomes the shell.

The parent is still our `/init`. It waits until the shell ends, and then it starts a new one.

## Step 1: Install BusyBox

```
sudo apt install -y busybox-static
```

The word `static` matters. As we saw in Episode 6, our system has no shared libraries, so every program must bring everything with it.

## Step 2: Teach PID 1 to start a shell

```
cd ~/my-linux
```

```
vim init/init.c
```

Delete the old content: type `ggdG`. Then press `i` and enter this:

```
#include <stdio.h>
#include <stdlib.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

static void start_shell(void)
{
    pid_t child = fork();           /* Make a copy of this process. */

    if (child < 0) {
        perror("fork");
        sleep(1);
        return;
    }

    if (child == 0) {               /* We are the copy: */
        setsid();                   /* start a new session, */
        execl("/bin/busybox",       /* and become the shell. */
              "busybox", "cttyhack", "sh", (char *)NULL);
        perror("execl");            /* Only reached if execl failed. */
        _exit(1);
    }

    /* We are PID 1: wait until the shell ends. */
    while (wait(NULL) != child)
        ;
}

int main(void)
{
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);

    /* Create /bin/ls, /bin/cat and so on, all pointing to BusyBox. */
    if (system("/bin/busybox --install -s /bin") != 0)
        printf("Could not install the BusyBox commands\n");

    struct utsname u;
    uname(&u);

    printf("\n");
    printf("==============================\n");
    printf("    Welcome to Tiny Linux!\n");
    printf("==============================\n");
    printf("Kernel: %s %s (%s)\n", u.sysname, u.release, u.machine);
    printf("Type 'poweroff -f' to switch off.\n\n");
    fflush(stdout);

    /* PID 1 must never exit, so start a new shell each time one ends. */
    for (;;)
        start_shell();
}
```

Save and quit with `Esc`, `:wq` and `Enter`.

Start reading at `main`. The three `mount` lines are the same as before. Then comes this:

**`busybox --install -s /bin`** creates a link for every command: `/bin/ls`, `/bin/cat` and many more. They all point to the same BusyBox file.

**`for (;;) start_shell();`** is the endless loop that keeps PID 1 alive. The old one slept. This one always has a shell running.

Now look at `start_shell`. The interesting line is the first one:

**`pid_t child = fork();`** is one call that returns *twice*, once in each copy. In the child, the answer is `0`. In the parent, it is the child's PID. That is how each copy knows which one it is.

**`execl`** turns the child into BusyBox. If it works, it never returns, because our code is no longer there to return to. So the `perror` line below it only runs if something went wrong.

**`wait`** makes the parent sleep until a child ends.

**`setsid`** and **`cttyhack`** connect the shell to your terminal, so that `Ctrl+C` works inside your Linux.

## Step 3: Add BusyBox to the archive

```
vim rootfs/files.txt
```

Type `ggdG` again to empty the file, and enter this:

```
dir   /dev          0755 0 0
dir   /proc         0755 0 0
dir   /sys          0755 0 0
dir   /bin          0755 0 0
dir   /tmp          1777 0 0
nod   /dev/console  0600 0 0 c 5 1
file  /init         build/init 0755 0 0
file  /bin/busybox  /usr/bin/busybox 0755 0 0
slink /bin/sh       busybox 0777 0 0
```

There are four new lines: a folder for the commands, a folder for temporary files, BusyBox itself, and a link. `slink` means symbolic link. It makes `/bin/sh` point to BusyBox, because `system()` in our code needs a program with that name.

## Step 4: Change the script

```
vim scripts/run-linux.sh
```

Only the end of the last line is different. Replace `-display none -serial stdio` with `-nographic`, so that the file looks like this:

```
#!/usr/bin/env bash
# Build /init and the initramfs, then boot them with the kernel.
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -nographic -no-reboot
```

Until now, `Ctrl+C` stopped QEMU. With `-nographic`, it goes to the shell inside your Linux instead, just like in a normal terminal.

## Step 5: Boot it

```
bash scripts/run-linux.sh
```

The kernel messages scroll past. Then your welcome message appears, and below it something new:

```
~ #
```

That's a prompt, in your own Linux, and it's waiting for you. (If a late kernel message lands on top of it, press `Enter`.)

Try these, one at a time:

```
ls /
```

```
uname -a
```

```
echo hello > /tmp/note.txt
```

```
cat /tmp/note.txt
```

Look at what `ls /` shows. There are only a few names, and most of them come from the list you wrote.

When you have finished, switch it off:

```
poweroff -f
```

This also closes QEMU. If you ever get stuck, press `Ctrl+A`, let go, and then press `X`.

## Now explore, and break it

Boot again, and try these inside your Linux.

**Find yourself.** Run `ps`. The first line is your program:

```
    1 0        /init
```

Most of the others have names in square brackets. Those are parts of the kernel itself. Near the bottom, you will find `sh`, your shell.

**Leave the shell.** Type `exit`. The shell ends, and a new one appears right away. That's your loop at work. Run `ps` again: the new `sh` has a different PID.

**Try to kill PID 1.** On most systems, `kill -9` ends any program. So:

```
kill -9 1
```

Nothing happens. The kernel protects PID 1 from this, even when the order comes from root.

**Look for your note.** Switch off, boot again, and run `cat /tmp/note.txt`. The file is gone. The whole filesystem is in memory, so every start is a fresh start.

**Read the kernel messages again.** They went by quickly, but the kernel keeps them:

```
dmesg | more
```

`Space` shows the next page, and `q` quits.

**Add your own command.** Switch off your Linux. On Ubuntu, create a new file:

```
vim init/hello.c
```

```
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    printf("Hello! I am PID %d\n", getpid());
    printf("My parent is PID %d\n", getppid());
    return 0;
}
```

Compile it:

```
gcc -static -O2 -o build/hello init/hello.c
```

Add this line at the end of `rootfs/files.txt`:

```
file  /bin/hello    build/hello 0755 0 0
```

Boot, and type `hello`:

```
Hello! I am PID 63
My parent is PID 62
```

Your numbers may be different. Now type `echo $$`, which prints the PID of the shell. It is the same as the parent's number. The shell started your program in the same way that you started the shell: with `fork` and `exec`.

**Break the one rule again.** In `init.c`, delete the line `for (;;)`, but keep `start_shell();`. Boot, and type `exit`:

```
Kernel panic - not syncing: Attempted to kill init! exitcode=0x00000000
```

There was no loop to start a new shell, so `main` ended, and PID 1 ended with it. Put the line back.

## What's next

You have a working Linux system. You compiled its kernel, you wrote its first program, and you know why each line in its file list is there.

But it only runs with a long QEMU command on your computer. You can't give it to a friend.

In Episode 8, we pack everything into one file: a bootable **ISO**, like the one you download to install Ubuntu. It will have its own boot menu, and it can start in VirtualBox or VMware.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

Which command did you add to your Linux? Tell me in the comments.
