# Episode 4 video script: Enter 64-bit mode

**Title:** Memory Addresses Are Fake. Let's Build the Tables | Build Your Own Linux #4

**Thumbnail:** the grey, green and yellow messages, with "16 → 32 → 64"

**Viewer:** a student who finished Episode 3 and sees the green 32-bit message

**SAY** is what you read aloud. **SHOW** is what is on screen.

## Before you record

- Start with the project as it was at the end of Episode 3. Check that the green message still appears.
- Make the terminal and Vim font large, at least 18 pt.
- Keep a finished copy of the new `stage2.asm` in another folder, in case typing goes wrong.
- Prepare three graphics: a phone contact list, the chain of page tables, and the four switches.
- This is the longest file so far. Speed up the typing in scenes 5 and 6, because viewers know most of that code from Episode 3.

---

## 1. Hook

**SHOW:** Two program windows side by side. An arrow from each one points to the same address, `0x400000`.

**SAY:**
Here are two programs. They can both store something at exactly the same memory address, at the same time, and neither one will ever notice.

How is that possible? Because the addresses they use aren't real.

Today we build the system behind that trick. And it gets us into 64-bit mode.

## 2. Virtual memory

**SHOW:** The contact list graphic. A name on the left, a phone number on the right. Then change the labels to "virtual address" and "physical address".

**SAY:**
Welcome to episode four of Build Your Own Linux. Last time we reached 32-bit mode. Today we make the final jump, into 64-bit mode, which is also called long mode.

But the CPU won't let us in until we set up something called paging.

Think of the contact list on your phone. You tap a name, and the phone looks up the real number. Paging does the same for memory. Your program uses a virtual address, and the CPU looks up the physical one.

An operating system gives every program its own contact list. That's why two programs can use the same address and never meet.

We only have one program, so our list can be very simple. Every address leads to itself. That's called an identity map.

## 3. The plan

**SHOW:** The list. Keep it in a corner of the screen, and highlight each step when you reach it.

1. Ask the CPU
2. Go to 32-bit mode
3. Build the page tables
4. Flip four switches
5. Far jump

**SAY:**
Here's the plan. We ask the CPU if it has a 64-bit mode. We go to 32-bit mode, like last time. We build the page tables. We flip four switches. And we jump.

## 4. Code: ask the CPU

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

    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000001
    jb no_long_mode
    mov eax, 0x80000001
    cpuid
    test edx, 1 << 29
    jz no_long_mode
```

**SAY:**
Some older CPUs don't have a 64-bit mode. If we just tried it, they would crash, and we wouldn't know why. So we ask first.

The instruction is called C-P-U-I-D. We put a question number in E-A-X, and the CPU answers.

Older CPUs may not know the question we want to ask. So first we ask: which questions are allowed? Then comes the real one, about features. Bit twenty-nine of the answer means: yes, I have long mode.

## 5. Code: the parts you know

**SHOW:** Type this part, sped up:

```
    in al, 0x92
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
```

**SAY:**
This part is from last time. We turn on A20, load the GDT, set one bit in C-R-zero, and jump to 32-bit code.

Below that is the place we go if the answer was no. It prints a message and stops. And then our usual print function.

## 6. Code: the GDT and 32-bit mode

**SHOW:** Keep typing, sped up. Slow down for `gdt_code64`, and highlight `11001111b` and `10101111b`.

```
gdt_start:
    dq 0
gdt_code32:
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 11001111b, 0x00
gdt_data:
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b, 11001111b, 0x00
gdt_code64:
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 10101111b, 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE32_SEG equ gdt_code32 - gdt_start
DATA_SEG   equ gdt_data   - gdt_start
CODE64_SEG equ gdt_code64 - gdt_start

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
    jz .printed
    out 0xE9, al
    mov [edi], ax
    add edi, 2
    jmp .next
.printed:
```

**SAY:**
The GDT has one new entry, for 64-bit code. Compare it with the 32-bit one. Two switches have changed places. One means 32-bit, and the other one means 64-bit.

Then we arrive in 32-bit mode, and print the green message. That's exactly what we did last time.

## 7. Code: the page tables

**SHOW:** The chain graphic: `CR3 → 0x1000 → 0x2000 → 0x3000 → 2 MB of memory`. Then type:

```
    mov edi, 0x1000
    xor eax, eax
    mov ecx, 3 * 4096 / 4
    rep stosd

    mov dword [0x1000], 0x2003
    mov dword [0x2000], 0x3003
    mov dword [0x3000], 0x0083
```

**SAY:**
Now the new part. Let's go slowly here.

The CPU doesn't use one giant list. It uses a chain of small tables. The first one points to the second, the second points to the third, and the third points to the memory.

We put them at one thousand, two thousand and three thousand, in hex. First we clear them, so old data can't be mistaken for an entry.

Then, three lines to link them. Look at this number: two-zero-zero-three. It's really two things in one. Two thousand is the address of the next table. And the three at the end is two switches: present, and writable.

The last line has address zero. And the eight says: stop here, this is one big page of two megabytes.

So the first two megabytes lead to themselves. That covers our code, our stack, and the screen.

## 8. Code: the four switches

**SHOW:** The four switches graphic. Turn each one on as you type it:

```
    mov eax, 0x1000
    mov cr3, eax

    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax

    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr

    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax

    jmp CODE64_SEG:lm_start
```

**SAY:**
Now we turn it on. Four switches.

C-R-three gets the address of our first table.

Bit five of C-R-four selects the bigger table format that long mode needs.

Then a special register called EFER. It has its own instructions to read and write it. Bit eight says: long mode is allowed.

And the big one: bit thirty-one of C-R-zero turns on paging. From the very next instruction, every address goes through our tables. If they're wrong, we crash right here.

And then, our last far jump.

## 9. Code: 64-bit mode

**SHOW:** Keep typing. Highlight `rsi`, `rdi` and `rsp`.

```
[BITS 64]
lm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov rsp, 0x90000

    mov rsi, msg64
    mov rdi, 0xB8000 + (14 * 160)
    mov ah, 0x0E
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

**SAY:**
And this is 64-bit code. Look at the names. E-S-I is now R-S-I. The registers have doubled in size again.

The print loop is the same as before. This time we use row fourteen, and yellow.

**SHOW:** Press `Esc`, then type `:wq` and press `Enter`.

## 10. Run it

**SHOW:** Type the command, and pause before pressing `Enter`.

```
bash scripts/run-boot.sh
```

**SAY:**
Three modes, three tables, one chance. Let's go.

**SHOW:** All three messages appear. Zoom in on the yellow one, and stay silent for two seconds.

**SAY:**
Sixteen. Thirty-two. Sixty-four. We just took a CPU through decades of computer history, in one small program.

## 11. See virtual memory happen

**SHOW:** Add the second line below the first, and then change the screen address in the 64-bit code:

```
    mov dword [0x3000], 0x0083
    mov dword [0x3008], 0x0083
```

```
    mov rdi, 0x200000 + 0xB8000 + (14 * 160)
```

**SAY:**
Now let me prove that these addresses aren't real.

I'll add a second entry to the last table. It's for the next two megabytes, but it leads to the same physical memory as the first one.

And now I'll write the message two megabytes higher. That's a completely different address.

**SHOW:** Run the script. The yellow message appears in the same place.

**SAY:**
Same place on the screen! Two names in the contact list, and one phone number. That's virtual memory.

## 12. Break it

**SHOW:** Undo both changes. Then run:

```
bash scripts/run-boot.sh -cpu qemu32
```

**SAY:**
Now let's give it a CPU that has no 64-bit mode. QEMU can pretend to be one.

And we get our own clear message, instead of a crash. That's why we asked first.

**SHOW:** Change `0x0083` to `0x0000`. Run the script normally. The QEMU window closes.

**SAY:**
And what if the map is empty? I'll change this last entry to zero.

It's gone. We turned on paging, the CPU tried to look up its next instruction, and found nothing. That's our old friend from last time, the triple fault.

**SHOW:** Change it back to `0x0083`.

## 13. Next episode

**SHOW:** Three boxes: "16-bit ✓", "32-bit ✓", "64-bit ✓". Then a fourth one: "Linux".

**SAY:**
Think about what you've done in four episodes. You wrote a boot sector, loaded code from a disk, and brought a CPU all the way to 64 bits.

In the next episode, we meet the real thing. We'll download the source code of the Linux kernel, compile it ourselves, and boot it. And then it will crash, and we'll be very happy about it. You'll see why.

Your homework: print your name on row sixteen, in 64-bit mode. You'll need a second print loop, with new label names.

The written version and the full course are in the description. Subscribe, and I'll see you in episode five!

---

## YouTube description

```
The memory addresses your programs use aren't real. In this video, we build page tables, turn on paging and switch the CPU to 64-bit long mode, in assembly. This is Episode 4 of Build Your Own Linux, a step-by-step series for students and beginners.

You will learn:
- What virtual memory and paging are
- How to ask the CPU what it supports with cpuid
- How to build simple page tables
- How to enter 64-bit long mode

Watch Episode 3 first: [ADD EPISODE 3 VIDEO LINK]

Full course and code: https://github.com/rabbicse/tiny-linux
Written version: [ADD MEDIUM LINK]

Chapters:
[ADD TIMES AFTER EDITING. The first one must be 0:00]
Intro
What virtual memory is
The plan
Asking the CPU
The GDT and 32-bit mode
Page tables
The four switches
64-bit code
First run
Virtual memory in action
Breaking it on purpose
Next episode

#linux #assembly #osdev
```
