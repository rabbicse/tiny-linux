# Episode 7 video script: Add a shell

**Title:** I Typed My First Command in My Own Linux | Build Your Own Linux #7

**Thumbnail:** the prompt `~ #` below "Welcome to Tiny Linux!", with "IT WORKS"

**Viewer:** a student who finished Episode 6 and has seen "I am PID 1"

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the project as it was at the end of Episode 6. If you have already finished later episodes, record in a copy of your project folder with the Episode 6 versions of `init.c`, `files.txt` and `run-linux.sh`.
- Run `sudo apt install -y busybox-static` once before recording, so that the download doesn't slow you down.
- Make the terminal and Vim font large, at least 18 pt.
- Keep finished copies of all the files in another folder, in case typing goes wrong.
- Prepare two graphics. One shows `fork` and `exec`: one box labelled `init` becomes two, and then the second box changes into `sh`. The other shows many names (`ls`, `cat`, `ps`) with arrows to one BusyBox file.
- `dmesg` and `uname -a` can show your username, computer name or build time. Check what is on screen before you publish.

---

## 1. Hook

**SHOW:** The finished system. Type `ls /`, then `ps`. Scroll up to PID 1.

**SAY:**
This is a Linux system. But it's not Ubuntu, and I didn't download it. I compiled the kernel, and I wrote the first program it runs.

And today, it gets the one thing it was missing. A place to type.

## 2. Where we are

**SHOW:** The end of Episode 6: `I am PID 1`, and nothing after it.

**SAY:**
Welcome to episode seven of Build Your Own Linux. Last time, we wrote PID one, the first program that Linux runs. It said hello, and then it slept forever.

To make it useful, we need two things. A shell, which is the program that reads your commands. And the commands themselves, because ls and cat aren't part of the kernel. They're just programs.

## 3. BusyBox

**SHOW:** The BusyBox graphic.

**SAY:**
On Ubuntu, each command is its own file. We'll use something smaller, called BusyBox. It's one program with hundreds of commands inside, and a shell.

The trick is simple. It looks at the name you started it with. Call it ls, and it lists files. Call it cat, and it prints them. Your home router may well use it too.

**SHOW:** Type:

```
sudo apt install -y busybox-static
```

**SAY:**
We install the static version, because our system has no shared libraries.

## 4. Fork and exec

**SHOW:** The `fork` and `exec` graphic, one step at a time.

**SAY:**
Now, the most important idea today. How do you start a program?

PID one must never exit. So it can't just turn into a shell. Instead, Linux uses two steps.

Step one: fork. The program makes a copy of itself. Now there are two, a parent and a child.

Step two: exec. The child replaces itself with another program. Here, it becomes the shell. The parent is still PID one, and it waits.

Every command you type in a terminal starts like this.

## 5. Code: start a shell

**SHOW:** Open the file, type `ggdG` to empty it, press `i` and type:

```
cd ~/my-linux
```

```
vim init/init.c
```

```
#include <stdio.h>
#include <stdlib.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

static void start_shell(void)
{
    pid_t child = fork();

    if (child < 0) {
        perror("fork");
        sleep(1);
        return;
    }
```

**SAY:**
Let's write it. We start with a function called start shell, and its first line is fork.

This is a strange one. You call it once, but it returns twice, once in each copy. The child gets zero. The parent gets the child's process ID.

If it's less than zero, something went wrong, so we wait a second and try again later.

**SHOW:** Keep typing:

```
    if (child == 0) {
        setsid();
        execl("/bin/busybox",
              "busybox", "cttyhack", "sh", (char *)NULL);
        perror("execl");
        _exit(1);
    }

    while (wait(NULL) != child)
        ;
}
```

**SAY:**
If we got zero, we are the child. Set S I D and this funny word, c t t y hack, connect the shell to our terminal, so that Control C works.

And exec L turns us into BusyBox. If it works, the lines below never run, because our program isn't there any more.

The parent skips all of that, and comes to wait. It sleeps until the shell ends.

**SHOW:** Keep typing:

```
int main(void)
{
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);

    if (system("/bin/busybox --install -s /bin") != 0)
        printf("Could not install the BusyBox commands\n");
```

**SAY:**
In main, we mount the three special folders, like last time.

Then we ask BusyBox to install itself. That creates a link for every command it knows.

**SHOW:** Type the last part:

```
    struct utsname u;
    uname(&u);

    printf("\n");
    printf("==============================\n");
    printf("    Welcome to Tiny Linux!\n");
    printf("==============================\n");
    printf("Kernel: %s %s (%s)\n", u.sysname, u.release, u.machine);
    printf("Type 'poweroff -f' to switch off.\n\n");
    fflush(stdout);

    for (;;)
        start_shell();
}
```

**SAY:**
We print our welcome message. And at the end, there's the endless loop. It starts a shell, waits, and starts the next one. So PID one never exits.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 6. The list and the script

**SHOW:** Open the list, type `ggdG` and enter:

```
vim rootfs/files.txt
```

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

**SAY:**
Next, the list of files. The new lines are a folder for commands, a folder for temporary files, BusyBox itself, and a link called s h. That one is the standard name for a shell, and our code needs it.

**SHOW:** Save and quit. Open the script, and change the last line:

```
vim scripts/run-linux.sh
```

```
#!/usr/bin/env bash
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -nographic -no-reboot
```

**SAY:**
And one small change in the script. The last line now says no graphic. Until now, Control C stopped QEMU. From now on, it goes to our own Linux.

## 7. Boot it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
bash scripts/run-linux.sh
```

**SAY:**
Ready? Let's boot.

**SHOW:** The messages scroll past, and the prompt appears. Stay silent for two seconds. Then type each command:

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

**SAY:**
That's a prompt. In our own Linux.

Let's look around. There are only a few names here, and most of them come from our list.

This is our kernel, version seven point four, tiny. And we can write a file, and read it back.

## 8. Explore

**SHOW:** Type `ps`. Highlight PID 1, then `sh` near the bottom.

**SAY:**
Here's everything that's running. Number one is our program. The names in square brackets are parts of the kernel. And down here is our shell.

**SHOW:** Type `exit`. A new prompt appears.

**SAY:**
What if I leave the shell? A new one appears. That's our loop.

**SHOW:** Type:

```
kill -9 1
```

**SAY:**
Now something mean. Kill minus nine ends almost any program. Let's use it on PID one.

Nothing. The kernel protects it, even from root.

**SHOW:** Type `poweroff -f`. Boot again, and type `cat /tmp/note.txt`.

**SAY:**
Power off, and start again. Is our note still there?

It's gone. Everything is in memory, so every start is a fresh start.

## 9. Add your own command

**SHOW:** Switch off. Type:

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

```
gcc -static -O2 -o build/hello init/hello.c
```

**SAY:**
And this is my favourite part. Let's make our own command. It prints its own process ID, and the ID of its parent, the program that started it.

**SHOW:** Add this line at the end of `rootfs/files.txt`, and run the script:

```
file  /bin/hello    build/hello 0755 0 0
```

**SAY:**
One more line in the list, and we boot.

**SHOW:** Type `hello`, then `echo $$`. Highlight the two matching numbers.

**SAY:**
Hello! And look at the parent's number. Echo dollar dollar shows the ID of our shell, and it's the same one.

So the shell started our program the same way we started the shell. Fork, and exec.

## 10. Break it

**SHOW:** Switch off. In `init.c`, delete the line `for (;;)` and keep `start_shell();`. Run the script, and type `exit`. Highlight `Attempted to kill init!`.

**SAY:**
You know what comes next. Let's break it. I'll remove the loop, so we only start one shell. It boots, and everything looks fine. But now I type exit...

And panic! The shell ended, then our program ended, and PID one must never exit.

**SHOW:** Put the line back, and run the script once more to check that it works.

## 11. Next episode

**SHOW:** The running system, then a graphic of an ISO file.

**SAY:**
So that's a real, working Linux. And you know what every part of it does.

But it only runs on your computer, with a long command. In the next episode, we put it in one file, a bootable ISO with its own boot menu, just like the one you use to install Ubuntu.

Your homework: write your own command, and add it to your Linux. Then tell me in the comments what it does.

The written version and the full course are in the description. Subscribe, and I'll see you in episode eight!

---

## YouTube description

```
Our own Linux gets a shell! We add BusyBox, and write the C code that starts it with fork and exec. Then we type commands in a system we built ourselves. This is Episode 7 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What a shell is, and why ls is not part of the kernel
- How BusyBox fits hundreds of commands in one program
- How fork, exec and wait start every program
- How to add your own command to your Linux

To switch it off, type: poweroff -f
If you get stuck, press Ctrl+A, let go, then press X.

Watch Episode 6 first: [ADD EPISODE 6 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
What is missing
What BusyBox is
How fork and exec work
Writing the code
Files and script
First commands
Exploring the system
Adding your own command
Breaking it on purpose
Next episode

#linux #cprogramming #busybox
```
