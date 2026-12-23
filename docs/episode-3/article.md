# Your PC wakes up in 1980. Let's bring it forward.

*Build your own Linux from scratch, Episode 3: switching the CPU to 32-bit mode*

You can buy a new processor today with many cores and billions of transistors. Start it with a BIOS, and it begins by pretending to be a chip from around 1980.

This is called **real mode**. The CPU works in 16 bits, it can reach only about 1 MB of memory, and any program can overwrite any other. It exists so that very old software still works.

Every operating system has to leave real mode behind before it can do anything serious. Today we do it too, in five steps. And when we arrive, we will find that the BIOS can't help us any more.

![The virtual PC showing a grey 16-bit message and a green 32-bit message](boot-screen.png)

The grey line was printed by the BIOS. The green line was printed by us, by writing straight into the screen's memory.

You need the project from [Episode 2](https://github.com/rabbicse/tiny-linux#episode-2-load-more-code-from-disk), where Stage 1 loads a larger Stage 2 from the disk. Stage 1 doesn't change today.

## What we gain, and what we lose

The 32-bit mode is called **protected mode**. We gain:

- 32-bit registers. `AX` grows into `EAX`, and `SI` into `ESI`.
- Up to 4 GB of memory, instead of about 1 MB.
- Memory protection, which lets an operating system keep programs apart.

We lose one thing, and it matters straight away: the BIOS services we have been using are 16-bit code. In protected mode, `int 0x10` no longer prints a letter.

## The five steps

1. Turn on the **A20 line**, so that all memory can be reached.
2. Load the **GDT**, a table that describes memory to the CPU.
3. Set one bit in a control register called `CR0`.
4. Make a **far jump** into 32-bit code.
5. Set up the new data segments and the stack.

Don't worry if these names mean nothing yet. We will go through them one at a time, after the code.

## Write the new Stage 2

```
cd ~/my-linux
vim bootloader/stage2.asm
```

Delete the old code with `Esc`, `:%d` and `Enter`. Then press `i` and enter this:

```
[BITS 16]
[ORG 0x8000]

; ================= 16-bit real mode =================
start:
    mov si, msg16
    call print16                ; Our last chance to use the BIOS

    in al, 0x92                 ; Step 1: turn on the A20 line.
    or al, 00000010b            ; Bit 1 = A20 on
    and al, 11111110b           ; Bit 0 must be 0, or the PC resets.
    out 0x92, al

    cli                         ; No interrupts from here on.
    lgdt [gdt_descriptor]       ; Step 2: load the GDT.

    mov eax, cr0                ; Step 3: set bit 0 of CR0.
    or eax, 1
    mov cr0, eax

    jmp CODE_SEG:pm_start       ; Step 4: far jump into 32-bit code.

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

; ======================= GDT ========================
gdt_start:
    dq 0                        ; Entry 0: must be empty.
gdt_code:                       ; Entry 1: code, 0 to 4 GB
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 11001111b, 0x00
gdt_data:                       ; Entry 2: data, 0 to 4 GB
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b, 11001111b, 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1  ; Size of the table, minus 1
    dd gdt_start                ; Address of the table

CODE_SEG equ gdt_code - gdt_start   ; 0x08
DATA_SEG equ gdt_data - gdt_start   ; 0x10

; ============== 32-bit protected mode ===============
[BITS 32]
pm_start:
    mov ax, DATA_SEG            ; Step 5: new segments and stack.
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, 0x90000

    mov esi, msg32
    mov edi, 0xB8000 + (12 * 160)   ; Screen memory, row 12
    mov ah, 0x0A                    ; Light green
.next:
    lodsb
    test al, al
    jz .hang
    out 0xE9, al
    mov [edi], ax               ; Write the letter and its colour.
    add edi, 2
    jmp .next
.hang:
    hlt
    jmp .hang

msg16 db 'Stage 2: 16-bit real mode', 13, 10, 0
msg32 db 'Stage 2: 32-bit protected mode!', 0

times 4096 - ($ - $$) db 0
```

Save and quit, then use the script from Episode 2:

```
bash scripts/run-boot.sh
```

You should see the grey 16-bit message first, and a green one lower down:

```
Stage 2: 16-bit real mode

Stage 2: 32-bit protected mode!
```

It works. Now let's see why.

## Step 1: The A20 line

The first PCs could address only 1 MB of memory. If a program went past the end, the address wrapped around to 0, and some programs relied on that.

When later PCs got more memory, those old programs would have broken. So the designers put a switch on address line number 20, and left it off by default. With the switch off, the old wrap-around behaviour stays.

We want all our memory, so we turn it on. On many PCs, that is bit 1 of a hardware port called `0x92`. Bit 0 of the same port resets the computer, so we take care to keep it at 0.

## Step 2: The GDT

In protected mode, the CPU wants to know which areas of memory exist and what each one is for. We tell it with a table called the **Global Descriptor Table**, or GDT.

Ours is as simple as it can be:

- **Entry 0** is empty. The CPU requires that.
- **Entry 1** says "all 4 GB can be used for code".
- **Entry 2** says "all 4 GB can be used for data".

Both areas start at 0 and cover everything, so addresses mean exactly what they say. This is known as a **flat** memory model.

The binary numbers are rows of switches. For example, `10011010b` says that the area is present, that it has the highest privilege, and that it holds code which can also be read. You don't need to memorise them. Almost everyone looks them up.

Each entry is 8 bytes long, so entry 1 is at offset `0x08` and entry 2 is at `0x10`. We use those offsets to choose an entry, and that is what `CODE_SEG` and `DATA_SEG` are.

## Steps 3 and 4: The switch and the jump

`CR0` is a **control register**, which changes how the CPU itself behaves. Setting bit 0 turns on protected mode.

But the CPU still remembers its old 16-bit code segment. To load a new one, we use a **far jump**, which sets the code segment and the address in one instruction:

```
jmp CODE_SEG:pm_start
```

When it lands, the CPU is running 32-bit code. The line `[BITS 32]` just before `pm_start` tells NASM to produce 32-bit instructions from that point.

## Step 5: Print without the BIOS

First, we load the data entry into the segment registers and set up a new stack. Then comes the fun part.

In text mode, the screen is a piece of memory that starts at `0xB8000`. Whatever you write there appears on the screen. Each character takes two bytes:

- the letter
- its colour

So `mov [edi], ax` writes a letter from `AL` and a colour from `AH` in one go. Then we move 2 bytes along for the next letter.

A row has 80 characters, which makes 160 bytes. That is why row 12 starts at `0xB8000 + (12 * 160)`.

You have just written a tiny display driver.

## Now break it

After each experiment, put the code back as it was.

**Change the colour.** Replace `0x0A` with `0x1F` for white on blue, or `0x4F` for white on red. The first digit is the background, and the second is the letter.

**Move the message.** Change `12 * 160` to `20 * 160`, and it appears on row 20.

**Call the BIOS anyway.** Add this line just after `pm_start:`

```
    int 0x10
```

Run the script. The QEMU window closes almost at once, and the green message never appears.

The CPU looked for a 32-bit handler for that call, and there isn't one. That caused an error. It looked for a handler for the error, and there isn't one of those either. After the third failure in a row, the CPU gives up and resets. This is called a **triple fault**. On a real PC it means a sudden restart, but our script uses `-no-reboot`, so QEMU closes instead.

## What's next

Our CPU has left 1980 behind. It has 32-bit registers, 4 GB of address space, and its own way to write on the screen.

But the computer you are using right now runs in 64 bits. In Episode 4, we make the last jump, into the mode that modern Linux uses. For that we need one of the most important ideas in operating systems: **virtual memory**.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

Which colour did you choose for your message? Tell me in the comments.
