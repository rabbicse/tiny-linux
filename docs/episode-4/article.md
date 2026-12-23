# The memory addresses in your programs aren't real

*Build your own Linux from scratch, Episode 4: page tables and 64-bit mode*

Open two programs on your computer. Both can store something at exactly the same memory address, at the same time, and neither will ever notice the other.

How? The addresses they use aren't real. Every time a program touches memory, the CPU quietly translates the address into a different one. This is called **virtual memory**, and Linux depends on it.

It is also the ticket into 64-bit mode. The CPU won't let us in until we have set it up. So today we build the translation tables ourselves, and then make the last jump.

![The virtual PC showing a grey 16-bit message, a green 32-bit message and a yellow 64-bit message](boot-screen.png)

Three lines, three CPU modes, one program.

You need the project from [Episode 3](https://github.com/rabbicse/tiny-linux#episode-3-enter-32-bit-mode). Again, only Stage 2 changes.

## Addresses that need looking up

Think of the contact list on your phone. You tap a name, and the phone looks up the real number.

Memory works in a similar way. The address in your program is the name. It is called a **virtual address**. The place in the memory chips is the number, called the **physical address**. The contact list is a set of **page tables**, and the whole system is called **paging**.

An operating system gives each program its own contact list. That is how two programs can use the same address without meeting each other.

We have only one program, so we need only the simplest list possible: every address leads to itself. Address 5 means 5. This is called an **identity map**.

## The plan

1. Ask the CPU whether it has a 64-bit mode at all.
2. Switch to 32-bit mode, as in Episode 3.
3. Build three small page tables.
4. Flip the switches that turn on paging and 64-bit mode.
5. Make a far jump into 64-bit code.

The 64-bit mode is called **long mode**.

## Write the new Stage 2

```
cd ~/my-linux
vim bootloader/stage2.asm
```

Delete the old code with `Esc`, `:%d` and `Enter`. Then press `i` and enter this. It is our longest file so far, but you will recognise about half of it:

```
[BITS 16]
[ORG 0x8000]

; ================= 16-bit real mode =================
start:
    mov si, msg16
    call print16

    mov eax, 0x80000000         ; Ask the CPU: which questions can I ask?
    cpuid
    cmp eax, 0x80000001
    jb no_long_mode
    mov eax, 0x80000001         ; Ask the CPU: which features do you have?
    cpuid
    test edx, 1 << 29           ; Bit 29 = long mode
    jz no_long_mode

    in al, 0x92                 ; Turn on the A20 line.
    or al, 00000010b
    and al, 11111110b
    out 0x92, al

    cli
    lgdt [gdt_descriptor]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp CODE32_SEG:pm_start

no_long_mode:
    mov si, msg_no_lm
    call print16
.hang:
    cli
    hlt
    jmp .hang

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
    dq 0                        ; 0x00: empty
gdt_code32:                     ; 0x08: 32-bit code
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 11001111b, 0x00
gdt_data:                       ; 0x10: data
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b, 11001111b, 0x00
gdt_code64:                     ; 0x18: 64-bit code
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 10101111b, 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE32_SEG equ gdt_code32 - gdt_start
DATA_SEG   equ gdt_data   - gdt_start
CODE64_SEG equ gdt_code64 - gdt_start

; ============== 32-bit protected mode ===============
[BITS 32]
pm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, 0x90000

    mov esi, msg32
    mov edi, 0xB8000 + (12 * 160)   ; Row 12
    mov ah, 0x0A                    ; Light green
.next:
    lodsb
    test al, al
    jz .printed
    out 0xE9, al
    mov [edi], ax
    add edi, 2
    jmp .next
.printed:

    ; Clear the memory for the three page tables.
    mov edi, 0x1000
    xor eax, eax
    mov ecx, 3 * 4096 / 4
    rep stosd

    ; Link the tables together.
    mov dword [0x1000], 0x2003  ; PML4 entry 0 -> table at 0x2000
    mov dword [0x2000], 0x3003  ; PDPT entry 0 -> table at 0x3000
    mov dword [0x3000], 0x0083  ; PD entry 0   -> 2 MB page at address 0

    mov eax, 0x1000             ; Tell the CPU where the first table is.
    mov cr3, eax

    mov eax, cr4                ; Turn on PAE, the larger table format.
    or eax, 1 << 5
    mov cr4, eax

    mov ecx, 0xC0000080         ; Allow long mode (EFER register, bit 8).
    rdmsr
    or eax, 1 << 8
    wrmsr

    mov eax, cr0                ; Turn on paging. Long mode is now active.
    or eax, 1 << 31
    mov cr0, eax

    jmp CODE64_SEG:lm_start     ; Far jump into 64-bit code.

; ================= 64-bit long mode =================
[BITS 64]
lm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov rsp, 0x90000

    mov rsi, msg64
    mov rdi, 0xB8000 + (14 * 160)   ; Row 14
    mov ah, 0x0E                    ; Yellow
.next:
    lodsb
    test al, al
    jz .hang
    out 0xE9, al
    mov [rdi], ax
    add rdi, 2
    jmp .next
.hang:
    hlt
    jmp .hang

msg16     db 'Stage 2: 16-bit real mode', 13, 10, 0
msg_no_lm db 'Stage 2: this CPU has no 64-bit mode', 13, 10, 0
msg32     db 'Stage 2: 32-bit protected mode!', 0
msg64     db 'Stage 2: 64-bit long mode!', 0

times 4096 - ($ - $$) db 0
```

Save and quit, then run it:

```
bash scripts/run-boot.sh
```

You should see three messages, in grey, green and yellow:

```
Stage 2: 16-bit real mode

Stage 2: 32-bit protected mode!

Stage 2: 64-bit long mode!
```

That yellow line was printed by 64-bit code. Let's see how we got there.

## Step 1: Ask before you jump

Some older CPUs have no 64-bit mode. If we tried to switch one of them, it would crash without telling us why.

The `cpuid` instruction lets us ask first. We put a question number in `EAX`, and the CPU puts its answers in the registers. Question `0x80000001` is about extra features, and bit 29 of `EDX` means "I have long mode".

Older CPUs may not know that question, so we first ask which question numbers are allowed. If the answer is no at either point, we print a message and stop.

We do this at the very beginning, while the BIOS can still print for us.

## Step 2: One new GDT entry

The way into 32-bit mode is the same as in Episode 3. The only change is a third entry in the GDT, for 64-bit code.

Compare the third values of the two code entries:

```
11001111b    32-bit code
10101111b    64-bit code
```

Two switches have changed places. One means "32-bit", and the other means "64-bit".

## Step 3: Build the page tables

The CPU doesn't use one huge list. It uses a chain of smaller tables, where each one points to the next:

```
CR3 -> PML4 -> PDPT -> PD -> 2 MB of memory
       0x1000  0x2000  0x3000   starting at 0
```

The names look frightening, but they are only the names of the levels. Each table is 4096 bytes, and we use just the first entry of each. We clear all three first, so that no old data is mistaken for an entry.

Then three lines link them together:

```
mov dword [0x1000], 0x2003
mov dword [0x2000], 0x3003
mov dword [0x3000], 0x0083
```

Each number holds an address and some switches at the same time. Take `0x2003`. The address is `0x2000`, the next table. The `3` at the end is two switches: 1 for "present" and 2 for "writable".

In the last line, the address is 0. The `3` means the same as before, and the `8` in front of it says "stop here, this is one big page of 2 MB".

So the first 2 MB of virtual memory lead to the first 2 MB of physical memory. That covers our code, our stack and the screen.

## Step 4: Four switches

Now we tell the CPU about our tables and turn everything on:

- **`CR3`** gets `0x1000`, the address of the first table.
- **`CR4`, bit 5** selects the larger table format that long mode needs.
- **`EFER`, bit 8** allows long mode. `EFER` is a special register, so it has its own instructions: `rdmsr` to read it and `wrmsr` to write it.
- **`CR0`, bit 31** turns on paging.

That last one is the big moment. From the next instruction on, every address goes through our tables.

## Step 5: The last jump

Long mode is now active, but the CPU is still reading our code as 32-bit instructions. Just like last time, a far jump loads the new code segment:

```
jmp CODE64_SEG:lm_start
```

On the other side, the registers have grown again. `ESI` is now `RSI`, and `EDI` is `RDI`. The printing loop works as before, because our identity map leaves the screen at `0xB8000`.

## See virtual memory happen

This is my favourite experiment. We will give the screen a second address.

Find the line that fills the table at `0x3000`, and add another below it:

```
    mov dword [0x3000], 0x0083
    mov dword [0x3008], 0x0083
```

Each entry is 8 bytes, so this is the second one. It covers the next 2 MB of virtual memory, but it leads to the *same* physical memory as the first.

Now find the 64-bit code, and add `0x200000` (2 MB) to the screen address:

```
    mov rdi, 0x200000 + 0xB8000 + (14 * 160)
```

Run it. The yellow message appears in exactly the same place, although we wrote to a completely different address. Two names in the contact list, one phone number.

## Now break it

After each experiment, put the code back as it was.

**Use a CPU without 64-bit mode.** QEMU can pretend to be one:

```
bash scripts/run-boot.sh -cpu qemu32
```

You get `Stage 2: this CPU has no 64-bit mode`, instead of a mysterious crash. That is why we asked first.

**Tear up the map.** Change `0x0083` to `0x0000` and run the script. The green message appears for a moment, and then QEMU closes.

We turned on paging with an empty map. The CPU tried to look up its very next instruction and found nothing. That is an error, and we have no code to handle errors, so it ends in the triple fault you met in Episode 3.

**Challenge:** print your name on row 16, in 64-bit mode. You will need a second printing loop with new label names.

## What's next

Look at how far you have come. In four episodes, you wrote a boot sector, loaded code from a disk, and took a CPU from its 16-bit startup mode to the 64-bit mode it uses today. You typed every byte of it.

Our bootloader has done its job as a teacher. In Episode 5, we meet the real thing: we download the source code of the **Linux kernel**, compile it ourselves, and watch it start.

And then it will crash. That is exactly what we want, and next time you will see why.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

Did all three lines appear on your first try? Tell me in the comments.
