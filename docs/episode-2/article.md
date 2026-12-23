# 512 bytes is too small for an operating system. Here's the trick every PC uses.

*Build your own Linux from scratch, Episode 2: a program that loads a bigger program*

In [Episode 1](https://github.com/rabbicse/tiny-linux#episode-1-your-first-boot-sector), we wrote a 512-byte program that runs on a PC with no operating system. It printed one line, and then we ran into a wall.

The BIOS loads the first 512 bytes of the disk and nothing more. A Linux kernel is many megabytes. So how does it ever get into memory?

The answer is a trick called a **two-stage bootloader**. The first tiny program has only one job: load a bigger one, and jump to it. Today we build exactly that.

![The virtual PC showing the text Stage 2 loaded](boot-screen.png)

That message is not in the first 512 bytes. It comes from a second program that our first program read from the disk by itself.

You need the tools and the `~/my-linux` folder from Episode 1.

## The plan

We will write two programs:

- **Stage 1** is 512 bytes. The BIOS loads it to address `0x7C00`, just like before.
- **Stage 2** is 4096 bytes. Stage 1 loads it to address `0x8000`.

Here is where everything goes:

```
        THE DISK                               MEMORY

 sector 0    ┌─────────┐   BIOS copies    0x7C00 ┌─────────┐
             │ Stage 1 │ ───────────────────────►│ Stage 1 │
 sectors 1–8 ├─────────┤   Stage 1 copies 0x8000 ├─────────┤
             │ Stage 2 │ ───────────────────────►│ Stage 2 │
             └─────────┘                         └─────────┘
```

A **sector** is a 512-byte block of the disk, so Stage 2 takes eight of them.

Notice that there are no file names. Files need a filesystem, and we don't have one. We can only say "give me sector 1". This way of numbering sectors from 0 is called **LBA**, or logical block addressing.

## Write Stage 1

Go to your project folder and open a new file:

```
cd ~/my-linux
vim bootloader/stage1.asm
```

Press `i` and enter this code:

```
[BITS 16]
[ORG 0x7C00]

    jmp 0x0000:start        ; Make sure the code segment is 0.

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    cld

    ; Ask the BIOS to read Stage 2 from the disk.
    ; The BIOS already put the boot drive's number in DL.
    mov si, disk_packet     ; SI = address of our request form
    mov ah, 0x42            ; BIOS function 0x42: read sectors
    int 0x13                ; Call the BIOS disk service.
    jc disk_error           ; Carry flag set = the read failed.

    jmp 0x0000:0x8000       ; Run Stage 2!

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

align 4, db 0
disk_packet:                ; The request form for function 0x42
    db 0x10                 ; Size of this form: 16 bytes
    db 0                    ; Always 0
    dw 8                    ; How many sectors to read
    dw 0x8000               ; Where to put them: offset...
    dw 0x0000               ; ...and segment
    dq 1                    ; First sector to read (LBA 1)

times 510 - ($ - $$) db 0
dw 0xAA55
```

Save and quit with `Esc`, `:wq` and `Enter`.

You already know most of this. The setup, the print loop and the boot signature are from Episode 1. Three things are new.

### The request form

In Episode 1, we used `int 0x10` to ask the BIOS to print a letter. `int 0x13` is its neighbour: the BIOS disk service.

Printing a letter needs only a couple of values, so they fit in registers. Reading a disk needs more. How many sectors? Starting where? Copied to which address? So the BIOS wants a small form, filled in and left in memory. That is `disk_packet`.

Read it like a sentence: "Read **8** sectors, starting at sector **1**, and put them at **0x8000**."

We put the form's address in `SI`, choose function `0x42`, and call the BIOS. It also needs to know which disk to read. The BIOS put that number in the `DL` register before it started us, and we haven't changed it.

### Checking for errors

`jc` means "jump if carry". The *carry flag* is a single bit inside the CPU, and the BIOS sets it when something goes wrong.

Without this check, a failed read would send us jumping into memory that holds no program. The PC would freeze or restart, and we would have no idea why. One line gives us a clear message instead.

### The jump

`int 0x13` only copies bytes. Copying a program doesn't run it.

The line that runs Stage 2 is `jmp 0x0000:0x8000`. After that jump, Stage 1 has finished its job.

## Write Stage 2

```
vim bootloader/stage2.asm
```

For now, Stage 2 only proves that it's alive:

```
[BITS 16]
[ORG 0x8000]                ; Stage 1 loads us here.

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

times 4096 - ($ - $$) db 0  ; Fill exactly 8 sectors.
```

Compare it with Episode 1, and you will find two important differences.

**The address is `0x8000`.** NASM needs to know where the code will be in memory, so that it can work out the address of `message`. It must match the place where Stage 1 puts us.

**There is no `0xAA55`.** Only the BIOS looks for the boot signature, and it only looks at the first sector. Our own Stage 1 doesn't ask for one.

## Let a script do the boring part

We now have two programs to build, and two places on the disk to put them. Doing that by hand every time is slow, and it's easy to forget a step. So let's write a script:

```
mkdir -p scripts
vim scripts/run-boot.sh
```

```
#!/usr/bin/env bash
# Build the bootloader, write it to the disk image, and boot it.
set -e                      # Stop at the first error.

DISK=build/tiny-disk.img

nasm -f bin bootloader/stage1.asm -o build/stage1.bin
nasm -f bin bootloader/stage2.asm -o build/stage2.bin

truncate -s 16M "$DISK"
dd if=build/stage1.bin of="$DISK" bs=512 seek=0 conv=notrunc status=none
dd if=build/stage2.bin of="$DISK" bs=512 seek=1 conv=notrunc status=none

qemu-system-x86_64 -drive format=raw,file="$DISK" -nic none -no-reboot "$@"
```

The two `dd` lines are the important ones. `bs=512` means "count in blocks of 512 bytes", and `seek` says how many blocks to skip on the disk before writing. Stage 1 skips none, so it goes in sector 0. Stage 2 skips one, so it starts at sector 1.

That is the same sector 1 we wrote in the request form. The script puts Stage 2 there, and Stage 1 looks for it there. If those two numbers disagree, nothing works.

## Boot it

```
bash scripts/run-boot.sh
```

```
Booting from Hard Disk...
Stage 2 loaded!
```

Those words exist only in Stage 2. For you to see them, the BIOS had to load Stage 1, Stage 1 had to read the disk, and the jump had to land in exactly the right place.

You just wrote a real bootloader. It's a small one, but it does the job that gives bootloaders their name.

## Now break it

After each experiment, put the code back as it was.

**Look past the end of the disk.** In `stage1.asm`, change `dq 1` to `dq 999999` and run the script. Our disk has only 32,768 sectors, so the read fails, and your error check does its job:

```
Stage 1: disk read failed
```

**Lie about the address.** In `stage2.asm`, change `[ORG 0x8000]` to `[ORG 0x9000]`. Now there is no message and no error. Stage 2 is loaded and running, but it looks for its text 4096 bytes too far along and finds only zeros. This kind of silent bug is common in low-level code, so it's good to meet it once on purpose.

**Change only Stage 2.** Give it a new message and run the script. Stage 1 doesn't need to change at all, because it doesn't care what Stage 2 does. That is what makes this design so useful.

## What's next

We have gone from 512 bytes to 4096, and we can load more by changing one number. But the CPU is still running in 16-bit mode, the way PCs worked around 1980. It can reach only about 1 MB of memory.

In Episode 3, we use our new space to switch the CPU into 32-bit mode. There's a catch: the moment we do, the BIOS stops helping us. We will have to put letters on the screen ourselves.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

Did the silent bug surprise you? Tell me in the comments what you tried and what happened.
