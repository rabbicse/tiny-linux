# Episode 3 video script: Enter 32-bit mode

**Title:** Your CPU Starts in 1980. Here's How to Escape | Build Your Own Linux #3

**Thumbnail:** the green `32-bit protected mode!` message, with "16-BIT → 32-BIT"

**Viewer:** a student who finished Episode 2 and has a working Stage 1, Stage 2 and `run-boot.sh`

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the project as it was at the end of Episode 2. Check that `Stage 2 loaded!` still appears.
- Make the terminal and Vim font large, at least 18 pt.
- Keep a finished copy of the new `stage2.asm` in another folder, in case typing goes wrong.
- Prepare two graphics: the five-step list, and a screen grid that shows letter and colour bytes.
- This episode has the most new words so far. Leave a short pause after each scene.

---

## 1. Hook

**SHOW:** A photo or drawing of a modern CPU. Then the text "16-bit, 1 MB of memory".

**SAY:**
You can buy a brand-new processor today, and when it starts with a BIOS, it pretends to be a chip from around 1980.

Sixteen bits. About one megabyte of memory. No protection at all.

Every operating system has to escape from that. Today, so do we.

## 2. What we gain and lose

**SHOW:** Two columns. Real mode: 16-bit, about 1 MB, BIOS works. Protected mode: 32-bit, 4 GB, BIOS crossed out.

**SAY:**
Welcome to episode three of Build Your Own Linux. In the last episode, our tiny Stage 1 loaded a bigger Stage 2. Now we have room to do something interesting with it.

The mode we start in is called real mode. The one we want is called protected mode. It has 32-bit registers, it can reach four gigabytes of memory, and it can keep programs apart from each other.

But there's a price. The BIOS services we've been using are 16-bit code. In protected mode, they stop working. So no more asking the BIOS to print a letter. We'll have to do it by ourselves.

## 3. The five steps

**SHOW:** The five-step list. Keep it in a corner of the screen, and highlight each step when you reach it.

1. Turn on A20
2. Load the GDT
3. Set a bit in CR0
4. Far jump
5. New segments and stack

**SAY:**
The switch takes five steps. Turn on something called A20. Load a table called the GDT. Set one bit in a control register. Do a far jump. And set up our segments and stack again.

If those words mean nothing to you, that's fine. We'll take them one by one.

## 4. Code: the last BIOS call, and A20

**SHOW:** Open the file, clear it with `:%d`, press `i` and type:

```
vim bootloader/stage2.asm
```

```
[BITS 16]
[ORG 0x8000]

start:
    mov si, msg16
    call print16

    in al, 0x92
    or al, 00000010b
    and al, 11111110b
    out 0x92, al
```

**SAY:**
We only change Stage 2 today. Stage 1 stays exactly as it is. In Vim, colon, percent, D clears the whole file.

First, we print a message with the BIOS, while we still can.

Then, step one: A20. This one has a fun story. The first PCs could only address one megabyte. If you went past the end, the address wrapped around to zero, and some programs relied on that.

So when later PCs got more memory, the designers added a switch to keep the old behaviour. It's called A20, because it controls address line number twenty. And we have to turn it on, just to use all our memory.

On many PCs, it's bit one of port ninety-two. Be careful with bit zero, because that one resets the computer.

## 5. Code: the switch

**SHOW:** Keep typing:

```
    cli
    lgdt [gdt_descriptor]

    mov eax, cr0
    or eax, 1
    mov cr0, eax

    jmp CODE_SEG:pm_start
```

**SAY:**
Now we turn interrupts off, because the BIOS code that handles them won't work after the switch.

Step two: L-GDT loads our table. We'll write that table in a minute.

Step three: we read the control register C-R-zero, set its lowest bit, and write it back. That one bit turns on protected mode.

And step four: the far jump. The CPU still remembers its old 16-bit code segment. A far jump loads a new segment and a new address at the same time. When it lands, we're running 32-bit code.

## 6. Code: the 16-bit print function

**SHOW:** Keep typing:

```
print16:
    lodsb
    test al, al
    jz .done
    out 0xE9, al
    mov ah, 0x0E
    mov bx, 0x0007
    push si
    int 0x10
    pop si
    jmp print16
.done:
    ret
```

**SAY:**
This is our print loop from before. The only difference is R-E-T at the end, so we can call it like a function.

## 7. Code: the GDT

**SHOW:** Keep typing:

```
gdt_start:
    dq 0
gdt_code:
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 11001111b, 0x00
gdt_data:
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b, 11001111b, 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE_SEG equ gdt_code - gdt_start
DATA_SEG equ gdt_data - gdt_start
```

**SAY:**
Here's the part that scares people: the Global Descriptor Table. It's really just a list that tells the CPU what memory is for.

We have three entries. The first one must be empty. That's a rule.

The second one says: "all four gigabytes can be used for code". And the third says: "all four gigabytes can be used for data".

That's it. We're telling the CPU: here's all the memory, use it.

These binary numbers are rows of switches. This one, for example, says: present, highest privilege, code, readable. You don't need to memorise them. Almost everyone looks them up.

Each entry is eight bytes. So the code entry is at offset eight, and the data entry is at offset sixteen. Those are the numbers we use to pick an entry.

## 8. Code: 32-bit mode, and the screen

**SHOW:** Type the setup, and then show the screen grid graphic: `[S][colour][t][colour][a][colour]`, starting at `0xB8000`.

```
[BITS 32]
pm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, 0x90000

    mov esi, msg32
    mov edi, 0xB8000 + (12 * 160)
    mov ah, 0x0A
.next:
    lodsb
    test al, al
    jz .hang
    out 0xE9, al
    mov [edi], ax
    add edi, 2
    jmp .next
.hang:
    hlt
    jmp .hang

msg16 db 'Stage 2: 16-bit real mode', 13, 10, 0
msg32 db 'Stage 2: 32-bit protected mode!', 0

times 4096 - ($ - $$) db 0
```

**SAY:**
And now we're on the other side. BITS 32 tells NASM to produce 32-bit instructions from here.

Step five: we load the data entry into our segment registers, and set up a new stack.

Now, how do we print without the BIOS? This is my favourite part.

In text mode, the screen is just memory. It starts at B-eight-thousand. If you write a letter there, it appears on the screen. That's all there is to it.

Each character takes two bytes: the letter, and its colour. We keep the letter in A-L and the colour in A-H, so one instruction writes both. Then we move two bytes along.

One row has eighty characters, so that's 160 bytes. We start at row twelve, so we don't write over the BIOS text. And zero-A is light green.

You've just written a tiny display driver.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 9. Run it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
bash scripts/run-boot.sh
```

**SAY:**
If anything is wrong in that table, or in that jump, the CPU will crash instantly. So, let's find out.

**SHOW:** Both messages appear. Zoom in on the green one, and stay silent for two seconds.

**SAY:**
Look at that. The grey line came from the BIOS. The green line came from us, in 32-bit mode, with nobody helping.

## 10. Break it

**SHOW:** Change `0x0A` to `0x1F`, and `12 * 160` to `20 * 160`. Run the script. The message is now white on blue, on row 20.

**SAY:**
Let's play with it. One-F is white on blue. The first digit is the background, and the second is the letter. And let's move it down to row twenty. Nice.

**SHOW:** Change both back. Add `int 0x10` just after `pm_start:`. Run the script. The QEMU window closes.

**SAY:**
Now let's do something we shouldn't. I'll call the BIOS from 32-bit mode.

And QEMU is gone! What happened?

The CPU looked for a 32-bit handler for this call. There isn't one, so that's an error. Then it looked for a handler for the error. There isn't one of those, either. That's another error. And after the third failure, the CPU gives up and resets.

It's called a triple fault. On a real PC, the computer would suddenly restart. Our script tells QEMU to close instead.

If your own code closes QEMU like this, now you know what to look for.

**SHOW:** Remove the `int 0x10` line.

## 11. Next episode

**SHOW:** Three boxes: "16-bit ✓", "32-bit ✓", "64-bit ?".

**SAY:**
So we've escaped 1980. We have 32 bits, four gigabytes, and our own way to write on the screen.

But the computer you're watching this on is probably running in 64 bits. In the next episode, we make the final jump. And to do that, we need one of the biggest ideas in operating systems: virtual memory.

Your homework: put your name in the middle of the screen, in any colour you like. Tell me in the comments which colour you chose.

The written version and the full course are in the description. Subscribe, and I'll see you in episode four!

---

## YouTube description

```
Every PC with a BIOS starts in a 16-bit mode from around 1980. In this video, we switch the CPU to 32-bit protected mode and print to the screen without the BIOS. This is Episode 3 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- The difference between real mode and protected mode
- What the A20 line and the GDT are
- How to write directly to screen memory at 0xB8000
- What a triple fault is

Watch Episode 2 first: [ADD EPISODE 2 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
Real mode and protected mode
The five steps
Writing the switch
The GDT
Printing without the BIOS
First run
Breaking it on purpose
Next episode

#linux #assembly #osdev
```
