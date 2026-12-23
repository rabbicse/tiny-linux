# Episode 2 video script: Load more code from disk

**Title:** How Does an OS Fit in 512 Bytes? (It Doesn't) | Build Your Own Linux #2

**Thumbnail:** a tiny box labelled "512 bytes" pulling a much bigger box, and the words "THE BOOTLOADER TRICK"

**Viewer:** a student who watched Episode 1 and has a working `boot.asm`

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the `~/my-linux` folder as it was at the end of Episode 1.
- Delete `stage1.asm`, `stage2.asm` and the `scripts` folder if you made them while rehearsing.
- Make the terminal and Vim font large, at least 18 pt.
- Keep finished copies of all three files in another folder, in case typing goes wrong.
- Prepare the disk and memory animation for scene 3. You use it again in scenes 5 and 8.

---

## 1. Hook

**SHOW:** A small block labelled "512 bytes". Next to it, a huge block labelled "Linux kernel".

**SAY:**
When your PC starts, the BIOS loads 512 bytes from the disk. That's all you get.

But a Linux kernel is many megabytes. So how does it get into memory?

There's a clever trick behind that, and today you're going to build it yourself.

## 2. Where we are

**SHOW:** A few seconds of Episode 1's result: `Welcome to Tiny Linux!` in QEMU.

**SAY:**
Welcome to episode two of Build Your Own Linux. Last time, we wrote a program that runs with no operating system at all. It fills the first 512 bytes of the disk, and it prints one message.

If you haven't done that yet, start there. The link is in the description.

Today, that tiny program gets a new job. It's going to load a second, bigger program. This is called a two-stage bootloader.

## 3. The plan

**SHOW:** Animation: the disk on the left, memory on the right. First, sector 0 is copied to `0x7C00`, with the label "BIOS". Then sectors 1 to 8 are copied to `0x8000`, with the label "Stage 1".

**SAY:**
Here's the plan. On the disk, we have two programs.

Stage 1 is in sector zero. A sector is just a 512-byte block. The BIOS loads it for us, exactly like last time.

Then Stage 1 does something new. It reads the next eight sectors by itself, and puts them in memory at address eight thousand, in hex. That's Stage 2. And then it jumps there.

Notice there are no file names here. Files need a filesystem, and we don't have one. We can only say "give me sector one".

## 4. Stage 1: the start

**SHOW:** Terminal, then Vim. Press `i` and type:

```
cd ~/my-linux
vim bootloader/stage1.asm
```

```
[BITS 16]
[ORG 0x7C00]

    jmp 0x0000:start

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
Let's write Stage 1. Most of this is the same as last time: we set the segments to zero, and set up a stack.

There's one new line at the top, this jump. Some BIOSes start us with a different code segment. This jump makes sure it's zero, so the addresses are always what we expect.

## 5. Stage 1: reading the disk

**SHOW:** Keep typing:

```
    mov si, disk_packet
    mov ah, 0x42
    int 0x13
    jc disk_error

    jmp 0x0000:0x8000
```

**SAY:**
Now, the heart of the bootloader. It's only five lines.

Last time, INT ten was the BIOS screen service. INT thirteen is the disk service.

Reading a disk needs a lot of information. How many sectors? From where? To where? That's too much for a few registers. So we fill in a form in memory, and give the BIOS its address. That's the disk packet, and we'll write it in a minute.

Function forty-two means "read sectors".

The BIOS also needs to know which disk to read. It already put that number in the D-L register before it started us, so we just leave it alone.

Next, J-C: jump if carry. The carry flag is one bit inside the CPU, and the BIOS sets it when something goes wrong. Always check it. Otherwise, you jump into memory that has no program in it, and the PC just freezes or restarts.

And then this jump. This is important: INT thirteen only *copies* the bytes. This line is what *runs* them.

## 6. Stage 1: the error message

**SHOW:** Keep typing:

```
disk_error:
    mov si, error_msg
.next:
    lodsb
    test al, al
    jz halt
    out 0xE9, al
    mov ah, 0x0E
    mov bx, 0x0007
    push si
    int 0x10
    pop si
    jmp .next

halt:
    cli
.hang:
    hlt
    jmp .hang

error_msg db 'Stage 1: disk read failed', 13, 10, 0
```

**SAY:**
If the read fails, we print an error and stop. This is the same print loop from episode one, so I'll go quickly.

## 7. Stage 1: the form

**SHOW:** Keep typing. As you read each line aloud, highlight it.

```
align 4, db 0
disk_packet:
    db 0x10
    db 0
    dw 8
    dw 0x8000
    dw 0x0000
    dq 1

times 510 - ($ - $$) db 0
dw 0xAA55
```

**SAY:**
And here's the form. Let's fill it in together.

The first byte is the size of the form: hex ten, which is sixteen bytes. The next one is always zero.

Then: how many sectors? Eight.

Where should they go? Address eight thousand. That takes two values, an offset and a segment.

And where do we start reading? Sector one. We count from zero, so sector one is the second sector, right after us.

So the whole form says: "read eight sectors, starting at sector one, and put them at eight thousand."

And we finish with the boot signature, because the BIOS still checks this sector.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 8. Stage 2

**SHOW:** Open the second file and type:

```
vim bootloader/stage2.asm
```

```
[BITS 16]
[ORG 0x8000]

start:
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

halt:
    cli
.hang:
    hlt
    jmp .hang

message db 'Stage 2 loaded!', 13, 10, 0

times 4096 - ($ - $$) db 0
```

**SAY:**
Now Stage 2. For now it only prints a message, so we know it's alive. Two things are different from episode one.

First, the ORG line says eight thousand, because that's where Stage 1 puts us. These two numbers must match.

Second, at the end, there's no A-A-five-five. Only the BIOS looks for that signature, and it only looks at sector zero.

And we fill it up to 4096 bytes. That's exactly eight sectors.

## 9. The build script

**SHOW:** Create the script:

```
mkdir -p scripts
vim scripts/run-boot.sh
```

```
#!/usr/bin/env bash
# Build the bootloader, write it to the disk image, and boot it.
set -e

DISK=build/tiny-disk.img

nasm -f bin bootloader/stage1.asm -o build/stage1.bin
nasm -f bin bootloader/stage2.asm -o build/stage2.bin

truncate -s 16M "$DISK"
dd if=build/stage1.bin of="$DISK" bs=512 seek=0 conv=notrunc status=none
dd if=build/stage2.bin of="$DISK" bs=512 seek=1 conv=notrunc status=none

qemu-system-x86_64 -drive format=raw,file="$DISK" -nic none -no-reboot "$@"
```

**SAY:**
We have two programs now, and I don't want to type all these commands every time. So let's make a script.

"Set minus e" means: stop at the first error. Then we build both programs.

Now look at these two D-D lines. Seek means "skip this many blocks on the disk". Stage 1 skips zero, so it goes in sector zero. Stage 2 skips one, so it goes in sector one.

And that's the same sector one from our form. The script puts Stage 2 there, and Stage 1 goes looking for it there.

## 10. Boot it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
bash scripts/run-boot.sh
```

**SAY:**
Okay. For this to work, the BIOS has to load Stage 1, Stage 1 has to read the disk, and the jump has to land in exactly the right place. Let's see.

**SHOW:** `Stage 2 loaded!` appears. Stay silent for two seconds.

**SAY:**
Stage 2 loaded! Those words are not in our first 512 bytes. They came from a program that *we* loaded.

You just wrote a real bootloader.

## 11. Break it

**SHOW:** In `stage1.asm`, change `dq 1` to `dq 999999`. Run the script. The screen says `Stage 1: disk read failed`.

**SAY:**
You know what comes next. Let's break it.

First, I'll ask for a sector that doesn't exist, far past the end of the disk. "Disk read failed." That's our own error message, and our check works.

**SHOW:** Put `dq 1` back. In `stage2.asm`, change `[ORG 0x8000]` to `[ORG 0x9000]`. Run the script. No message appears.

**SAY:**
Let's put that back, and try something sneaky. I'll tell NASM the wrong address for Stage 2.

And now, nothing. No message, and no error. So what happened?

Pause the video for a moment and think about it.

**SHOW:** The memory diagram, with an arrow labelled `message` pointing 4096 bytes past the real text, at zeros.

**SAY:**
Stage 2 *is* running. But it looks for its message in the wrong place, and finds only zeros. And in our print loop, zero means "the message is finished".

No crash, and no error. Just silence. If you write low-level code, you will meet this kind of bug again.

**SHOW:** Put `[ORG 0x8000]` back.

## 12. Next episode

**SHOW:** A CPU labelled "16-bit, 1 MB", with an arrow to a CPU labelled "32-bit, 4 GB".

**SAY:**
So now we have room for real code. But our CPU is still running like it's 1980. It's in 16-bit mode, and it can only reach about one megabyte of memory.

Next time, we switch it to 32-bit mode. But there's a catch. When we do that, the BIOS stops helping us, and we have to put letters on the screen by ourselves.

Your homework: make Stage 2 print something of your own, without touching Stage 1. Tell me in the comments what it says.

The written version and the full course are in the description. Subscribe if you want to see the next step, and I'll see you in episode three!

---

## YouTube description

```
The BIOS loads only 512 bytes, so how does a whole operating system start? In this video, we write a two-stage bootloader: a tiny program that loads a bigger one from the disk. This is Episode 2 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- Why bootloaders have more than one stage
- How to read the disk using the BIOS (int 0x13)
- What sectors and LBA are
- How to automate your build with a small script

Watch Episode 1 first: [ADD EPISODE 1 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
The plan
Writing Stage 1
Writing Stage 2
The build script
First boot
Breaking it on purpose
Next episode

#linux #assembly #osdev
```
