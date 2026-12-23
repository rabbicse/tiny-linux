# Episode 1 video script: Your first boot sector

**Title:** I Wrote a Program That Runs With NO Operating System | Build Your Own Linux #1

**Thumbnail:** the QEMU window with `Welcome to Tiny Linux!`, and the words "512 BYTES. NO OS."

**Viewer:** a student who knows a little C and has never seen assembly

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with an empty `~/my-linux` folder, so viewers see every step.
- Install the tools already, so nobody watches a download.
- Make the terminal and Vim font large, at least 18 pt.
- Keep a finished `boot.asm` in another folder, in case typing goes wrong.
- Run every command once as a rehearsal, then delete the `bootloader` and `build` folders.

---

## 1. Hook

**SHOW:** The QEMU window booting to `Welcome to Tiny Linux!`. Zoom in on the message.

**SAY:**
This computer has no operating system. No Linux. No Windows. Nothing.

But it's printing a message, because I wrote the very first program it runs. That program is exactly 512 bytes long, and in this video you're going to write it too.

## 2. What we're building

**SHOW:** The map from the README: Power on → BIOS → Bootloader → Linux kernel → /init → Shell. Highlight "Bootloader".

**SAY:**
Welcome to episode one of Build Your Own Linux. In this series we go from an empty file to a small Linux system that boots, with a kernel you compiled and a shell you can type into.

Today is the first piece: the moment right after you press the power button.

You need a PC with Ubuntu Desktop, and it helps if you've seen a little C. You don't need to know any assembly. I'll explain it as we go.

## 3. How a PC starts

**SHOW:** A simple animation: a disk on the left, memory on the right. The first block of the disk is copied to memory, at a label that says `0x7C00`.

**SAY:**
When a classic PC starts, the CPU runs a small program on the motherboard called the BIOS. And the BIOS has no idea what Linux is. It follows one simple rule.

It reads the first 512 bytes of the disk. That's called the boot sector.

It checks the last two bytes. If they are five-five, A-A, the disk is bootable.

Then it copies those 512 bytes into memory, at address seven-C-zero-zero, and jumps there.

That's it. It never asks who wrote the code. So if we put our code in those 512 bytes, the computer runs it.

**SHOW:** Small caption: "Newer PCs use UEFI. Our virtual PC uses a BIOS."

**SAY:**
Quick note: most new PCs use something called UEFI, which works differently. Our virtual PC uses a BIOS, and it's the best place to learn.

## 4. Tools

**SHOW:** Terminal with the install command.

```
sudo apt install -y nasm qemu-system-x86 qemu-system-gui xxd vim
```

**SAY:**
We need three main tools. NASM turns assembly code into raw bytes. QEMU is a virtual PC, so we don't have to restart our real one. And Vim is our editor. The install command is in the description.

**SHOW:** Type these commands.

```
mkdir -p ~/my-linux
cd ~/my-linux
mkdir -p bootloader build
vim bootloader/boot.asm
```

**SAY:**
I'll make a project folder, with one folder for code and one for everything we build. And now we open our first file.

## 5. Code: getting ready

**SHOW:** Vim. Press `i`, then type:

```
[BITS 16]
[ORG 0x7C00]

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    cld
```

**SAY:**
The first two lines are notes for NASM. BITS 16, because every PC with a BIOS starts in an old 16-bit mode. And ORG seven-C-zero-zero, because that's where the BIOS will put us.

Next, we clean up. A register is a tiny storage box inside the CPU, and the BIOS doesn't promise what's inside most of them. So we set the ones we need.

X-O-R A-X with itself is a short way to say "make A-X zero". Then we copy that zero into the segment registers. In 16-bit mode, the CPU adds a segment to every address. With zero there, an address means exactly what it says.

The stack pointer goes just below our code, because the stack grows downwards.

And C-L-I and S-T-I turn interrupts off and on again, so nothing interrupts us halfway through.

## 6. Code: the print loop

**SHOW:** Keep typing:

```
    mov si, message

print_next:
    lodsb
    test al, al
    jz halt

    out 0xE9, al

    mov ah, 0x0E
    mov bx, 0x0007
    push si
    int 0x10
    pop si
    jmp print_next
```

**SHOW:** Put this C code beside it:

```
while (*si != 0) {
    bios_print(*si);
    si++;
}
```

**SAY:**
Now the fun part. If you know C, this loop will look familiar.

S-I points to the first letter of our message. The instruction LODSB reads one letter into A-L, and moves S-I to the next one.

If that letter is zero, the message is finished, so we jump to halt.

If not, we print it. And there's no printf here. Instead, we ask the BIOS. INT ten is like a function call into a library on the motherboard. The number in A-H picks the function, and zero-E means "print one character".

We push S-I before the call and pop it after, to keep our place safe.

And this OUT line sends the same letter to QEMU's debug console. It's optional, but it's very handy for testing.

## 7. Code: stopping, and the magic number

**SHOW:** Keep typing:

```
halt:
    cli
.hang:
    hlt
    jmp .hang

message db 'Welcome to Tiny Linux!', 13, 10, 0

times 510 - ($ - $$) db 0
dw 0xAA55
```

**SAY:**
When we finish, there's no operating system to go back to. If we didn't stop, the CPU would keep going and try to run our message as code. So we put it to sleep, forever.

Here's the message. Thirteen and ten move to a new line, and the zero marks the end.

Now these last two lines matter a lot. This one fills the empty space with zeros, up to byte 510.

And this one is the boot signature. We write A-A-five-five, but on disk it's stored as five-five, A-A, because PCs store the smallest byte first.

510 plus 2 is 512. One perfect boot sector.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 8. Build and check

**SHOW:** Run each command and pause on its output.

```
nasm -f bin bootloader/boot.asm -o build/boot.bin
stat -c '%s bytes' build/boot.bin
xxd build/boot.bin
```

**SAY:**
Let's build it. No output from NASM is good news.

It's 512 bytes. And we can look at every one of them.

**SHOW:** In the `xxd` output, highlight the message text on the right, then the zeros, then `55aa` at the end.

**SAY:**
This is the whole program. Here's our code. Here's the message, and you can actually read it on the right. Then lots of zeros. And at the very end: five-five, A-A.

## 9. Boot it

**SHOW:**

```
truncate -s 16M build/tiny-disk.img
dd if=build/boot.bin of=build/tiny-disk.img conv=notrunc
```

**SAY:**
Our virtual PC needs a hard disk, and a normal file can be one. So we create an empty 16-megabyte file, and copy our 512 bytes to the start.

Please be careful with D-D. The "O-F" part is where it writes. Make sure it's your image file, and never a real disk, because D-D will erase it without asking.

**SHOW:** Type the command, and pause before pressing `Enter`.

```
qemu-system-x86_64 -drive format=raw,file=build/tiny-disk.img -nic none
```

**SAY:**
And now, let's switch it on.

**SHOW:** The message appears. Stay silent for two seconds.

**SAY:**
There it is! There's no operating system in that window. Just a BIOS, and 512 bytes that you wrote.

## 10. Break it

**SHOW:** In Vim, change `0xAA55` to `0x0000`. Run the `nasm`, `dd` and `qemu` commands again. The screen says `Boot failed: not a bootable disk`.

**SAY:**
Now let's break it. I'll change the signature to zero, and touch nothing else.

"Not a bootable disk." Our code is still there, but the BIOS won't run it. That's how much those two bytes matter.

**SHOW:** Put `0xAA55` back. Change the message to your own name, rebuild and boot.

**SAY:**
Let's put it back, and make this computer say my name instead.

That's your homework, too. Make it say something of your own, and tell me in the comments what you chose.

## 11. Next episode

**SHOW:** The 512-byte block, with a much bigger block labelled "Operating system" that doesn't fit inside it.

**SAY:**
But we have a problem. 512 bytes is tiny, and the BIOS won't load any more than that. So how does something as big as Linux ever start?

The answer is a clever trick: our tiny program will load a bigger one. That's episode two.

The written version and the full course are linked in the description. If this helped you, subscribe so you don't miss the next one. See you there!

---

## YouTube description

```
Write a 512-byte program that runs on a PC with no operating system. This is Episode 1 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What happens when a PC starts
- What a boot sector is, and why it ends in 55 aa
- How to print text using only the BIOS
- How to test it safely in a virtual PC (QEMU)

Install the tools (Ubuntu Desktop):
sudo apt update
sudo apt install -y nasm qemu-system-x86 qemu-system-gui xxd vim

Full course: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
How a PC starts
Tools
Writing the code
Building it
First boot
Breaking it on purpose
Next episode

#linux #assembly #osdev
```
