# Tiny Linux: build your own Linux from scratch

A step-by-step course for students and beginners. You start with an empty file and 512 bytes. You finish with a bootable ISO that runs a Linux kernel you compiled, a first program you wrote, and a shell you can type commands into.

You need a 64-bit Intel or AMD PC running **Ubuntu Desktop**. You don't need any operating system experience. If you can open a terminal and have seen a little C, you can follow along.

## What you will build

| Episode | You build | You see |
|---|---|---|
| [0](#episode-0-set-up-your-workshop) | A workshop: an assembler and a virtual PC | The tools print their versions |
| [1](#episode-1-your-first-boot-sector) | A 512-byte program that runs with no operating system | `Welcome to Tiny Linux!` |
| [2](#episode-2-load-more-code-from-disk) | A bootloader that loads a second program from disk | `Stage 2 loaded!` |
| [3](#episode-3-enter-32-bit-mode) | The switch from 16-bit to 32-bit mode | A green message |
| [4](#episode-4-enter-64-bit-mode) | The switch from 32-bit to 64-bit mode | A yellow message |
| [5](#episode-5-compile-the-linux-kernel) | Your own Linux kernel | A kernel panic (a good one!) |
| [6](#episode-6-write-the-first-program-linux-runs) | `/init`, the first program Linux runs, in C | `I am PID 1` |
| [7](#episode-7-add-a-shell) | A working command line | `ls`, `ps` and `cat` work |
| [8](#episode-8-make-a-bootable-iso) | A bootable CD image with a boot menu | Your Linux in any virtual machine |

There is also a [troubleshooting table](#troubleshooting) and a [glossary](#glossary).

### Is this really "from scratch"?

Mostly, and it's worth being clear about which parts:

- **Episodes 1–4 are all yours.** You write every byte that runs after the BIOS. This is how you learn what a computer does when it starts.
- **Episodes 5–8 use the real Linux kernel.** It is millions of lines written by thousands of people, so you compile it instead of writing it. You then build the system around it.

Your bootloader from Episodes 1–4 does not load Linux. Loading Linux means following a long list of rules called the *Linux boot protocol*, so from Episode 8 a standard bootloader named GRUB does that job. After Episode 4 you will understand what GRUB is doing for you.

### The map

This is what happens when a PC with your finished system is switched on:

```text
Power on
   │
   ▼
BIOS          built into the PC; finds something to boot
   │
   ▼
Bootloader    loads the kernel into memory     ← you write a small one (Episodes 1–4)
   │
   ▼
Linux kernel  controls CPU, memory, devices    ← you compile it (Episode 5)
   │
   ▼
/init         the first program, PID 1         ← you write it (Episode 6)
   │
   ▼
Shell         you type commands                ← you add it (Episode 7)
```

### How each episode works

Every episode has the same shape: **the idea**, **write it**, **run it**, **how it works**, then **experiments**. Each command has its own box. Copy one box, press `Enter`, and wait for it to finish before you go to the next. If a command ends a line with `\`, it continues on the next line, so copy the whole box.

Three habits will save you hours:

1. **Compare your output with the expected output.** If they differ, stop and fix it before you go on.
2. **Rebuild after every edit.** The virtual PC boots the built image, not your source file.
3. **Do the experiments.** Breaking something on purpose teaches you what it was for.

---

## Episode 0: Set up your workshop

### The idea

You are going to write programs that run on a bare PC. Testing them on your real computer would mean rebooting it every time, so you use a **virtual PC**: a program that pretends to be a whole computer in a window. Your Ubuntu system stays safe, because your code runs only inside that window.

| Tool | What it does |
|---|---|
| **NASM** | An assembler. It turns assembly code into the raw bytes a CPU runs. |
| **QEMU** | The virtual PC. |
| **GCC** | The C compiler, used from Episode 5. |

### Step 1: Open a terminal

Press `Ctrl+Alt+T`, or open **Terminal** from the app menu. Every command in this course goes there.

### Step 2: Install the tools

```bash
sudo apt update
```

```bash
sudo apt install -y nasm qemu-system-x86 qemu-system-gui xxd vim
```

When `sudo` asks for your password, nothing appears while you type. That is normal.

Check that both tools work:

```bash
nasm -v
```

```bash
qemu-system-x86_64 --version
```

Each one should print a version number.

### Step 3: Create your project folder

```bash
mkdir -p ~/my-linux
```

```bash
cd ~/my-linux
```

```bash
mkdir -p bootloader init rootfs scripts build
```

| Folder | What goes in it |
|---|---|
| `bootloader/` | Your assembly code |
| `init/` | Your C code |
| `rootfs/` | The list of files inside your Linux system |
| `scripts/` | Small helper scripts |
| `build/` | Everything generated. You can delete it and build again. |

> **Every time you open a new terminal, run `cd ~/my-linux` first.** All commands in this course start from that folder unless they say otherwise.

### Step 4: Learn just enough Vim

We write all our files in **Vim**, a text editor that runs in the terminal. When the course says **Create `some/file`**, open it like this:

```bash
vim bootloader/boot.asm
```

Vim has two main modes. In **normal mode**, where you start, keys are commands. In **insert mode**, keys type text. If you get lost, press `Esc` to return to normal mode.

| To do this | Press |
|---|---|
| Start typing | `i` |
| Paste into the file | `i`, then `Ctrl+Shift+V` |
| Stop typing | `Esc` |
| Save and quit | `Esc`, then `:wq` and `Enter` |
| Quit without saving | `Esc`, then `:q!` and `Enter` |
| Undo | `Esc`, then `u` |
| Delete everything in the file | `Esc`, then `:%d` and `Enter` |

You will need the last one when the course says **Replace everything in `some/file`**.

Try it now: open the file above, press `i`, type a few words, then quit without saving.

✅ **Checkpoint:** both tools print a version, and `pwd` ends in `/my-linux`.

---

## Episode 1: Your first boot sector

**Goal:** print a message on a PC that has no operating system at all.

### The idea

When a PC starts, the CPU first runs the **BIOS**, a small program stored on the motherboard. The BIOS doesn't know what Linux is. It follows one simple rule:

1. Read the first 512 bytes of the disk. This block is called the **boot sector**.
2. Check that the last two bytes are `55 aa`. This is the **boot signature**, and it means "yes, I am bootable".
3. Copy those 512 bytes into memory at address `0x7C00`.
4. Jump there and run whatever it finds.

So if you put your own code in those 512 bytes, the PC runs it.

> **What does `0x` mean?** The number is in hexadecimal (base 16), which uses the digits 0–9 and then a–f. `0x10` is 16 and `0xFF` is 255. Two hex digits are exactly one byte, which is why low-level programmers like it.

### Write it

**Create `bootloader/boot.asm`**

```asm
[BITS 16]               ; The CPU starts in 16-bit mode.
[ORG 0x7C00]            ; The BIOS will load us at this address.

start:
    cli                 ; No interruptions while we set things up.
    xor ax, ax          ; AX = 0
    mov ds, ax          ; Data segment = 0
    mov es, ax          ; Extra segment = 0
    mov ss, ax          ; Stack segment = 0
    mov sp, 0x7C00      ; The stack grows down from here, below our code.
    sti                 ; Interruptions allowed again.
    cld                 ; Read strings forwards.

    mov si, message     ; SI = address of the first letter

print_next:
    lodsb               ; AL = letter at SI, then SI moves to the next one
    test al, al         ; Is it zero?
    jz halt             ; Yes: the message is finished.

    out 0xE9, al        ; Also send it to QEMU's debug console.

    mov ah, 0x0E        ; BIOS function 0x0E: print one character
    mov bx, 0x0007      ; Page 0, light grey
    push si             ; Keep SI safe during the BIOS call.
    int 0x10            ; Call the BIOS.
    pop si
    jmp print_next

halt:
    cli
.hang:
    hlt                 ; Put the CPU to sleep.
    jmp .hang           ; If anything wakes it, sleep again.

message db 'Welcome to Tiny Linux!', 13, 10, 0

times 510 - ($ - $$) db 0   ; Fill with zeros up to byte 510.
dw 0xAA55                   ; The boot signature: bytes 511 and 512.
```

### Run it

**1. Assemble it.** NASM turns the text into raw bytes:

```bash
nasm -f bin bootloader/boot.asm -o build/boot.bin
```

No output means it worked.

**2. Check it.** It must be exactly 512 bytes and end in `55 aa`:

```bash
stat -c '%s bytes' build/boot.bin
```

```bash
xxd -s 510 build/boot.bin
```

Expected:

```text
512 bytes
000001fe: 55aa                                     U.
```

**3. Make a virtual hard disk** and copy your program to its first sector:

```bash
truncate -s 16M build/tiny-disk.img
```

```bash
dd if=build/boot.bin of=build/tiny-disk.img conv=notrunc
```

`truncate` creates an empty 16 MiB file. `dd` copies the **i**nput **f**ile over the start of the **o**utput **f**ile. `conv=notrunc` means "don't cut the rest of the disk off".

> ⚠️ With `dd`, always check that `of=` is your `.img` file. Pointing it at a real disk such as `/dev/sda` erases that disk.

**4. Switch on the virtual PC:**

```bash
qemu-system-x86_64 -drive format=raw,file=build/tiny-disk.img -nic none
```

A window opens. After a few lines from the BIOS, you should see:

```text
Booting from Hard Disk...
Welcome to Tiny Linux!
```

🎉 That is your code, running with no operating system underneath. Close the window to switch the PC off.

**No window?** Show the message in the terminal instead, and press `Ctrl+C` to stop:

```bash
qemu-system-x86_64 -drive format=raw,file=build/tiny-disk.img -nic none -display none -debugcon stdio
```

This works because of the `out 0xE9, al` line, which sends each letter to QEMU as well as to the screen.

### How it works

**Registers** are tiny storage boxes inside the CPU. `AX` holds 16 bits, and `AH` and `AL` are its high and low halves. `SI` is often used to walk through text.

**Setting up.** The BIOS doesn't promise what is in most registers, so the first lines set the ones we need. In 16-bit mode, the CPU adds a *segment* to every address. Setting the segments to 0 means an address is simply what it says.

**The print loop** does what this C code does:

```c
while (*si != 0) {
    bios_print(*si);
    si++;
}
```

**`int 0x10`** asks the BIOS to do something with the screen. It is like calling a function in a library that lives on the motherboard. `AH` says which function you want.

**The message** ends with `13, 10, 0`. The first two move to a new line, and the `0` marks the end.

**The last two lines** make the file the right shape. `$` means "here" and `$$` means "the start", so `510 - ($ - $$)` is the number of bytes still empty. `0xAA55` is stored as `55 aa` because PCs store the smallest byte first. This is called **little-endian**.

### Experiments

After each change, repeat the `nasm`, `dd` and `qemu` commands.

1. Print your own name.
2. **Break it:** change `0xAA55` to `0x0000`. The BIOS now says the disk is not bootable. Change it back.
3. **Break it:** make the message 600 letters long. NASM refuses with an error that the `TIMES` value is negative. Your code no longer fits, which is exactly the problem Episode 2 solves.

✅ **Checkpoint:** your own message appears in the virtual PC.

---

## Episode 2: Load more code from disk

**Goal:** escape the 512-byte limit.

### The idea

The BIOS loads one sector and no more. Real bootloaders use a trick: the first tiny program has one job, which is to load a bigger one.

```text
        THE DISK                               MEMORY

 sector 0    ┌─────────┐   BIOS copies    0x7C00 ┌─────────┐
             │ Stage 1 │ ───────────────────────►│ Stage 1 │
 sectors 1–8 ├─────────┤   Stage 1 copies 0x8000 ├─────────┤
             │ Stage 2 │ ───────────────────────►│ Stage 2 │
             └─────────┘                         └─────────┘
```

There are no file names here. Files need a filesystem, and we don't have one. We just say "sector 1", counting from 0. This numbering is called **LBA** (logical block addressing).

We give Stage 2 eight sectors, which is 4096 bytes. That is enough for the next two episodes.

### Write it

**Create `bootloader/stage1.asm`**

```asm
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

**Create `bootloader/stage2.asm`**

```asm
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

Stage 2 has no `0xAA55`. Only the BIOS looks for the signature, and it only looks at sector 0.

### Run it

You now have two programs to assemble and two places to copy them to. Doing that by hand every time invites mistakes, so let a script do it.

**Create `scripts/run-boot.sh`**

```bash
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

Run it from the project folder:

```bash
bash scripts/run-boot.sh
```

Expected:

```text
Booting from Hard Disk...
Stage 2 loaded!
```

That text exists only in Stage 2, so the disk read and the jump both worked.

No window? Add the same options as before: `bash scripts/run-boot.sh -display none -debugcon stdio`.

### How it works

**`int 0x13`** is the BIOS disk service, just as `int 0x10` is its screen service. Function `0x42` has too many inputs to fit in registers, so you fill in a form in memory and give the BIOS its address. `db`, `dw` and `dq` write 1, 2 and 8 bytes.

**`jc`** means "jump if carry". The BIOS sets the CPU's *carry flag* when something fails. Always check it; otherwise you would jump into memory that holds no program.

**Loading is not running.** `int 0x13` only copies bytes. The `jmp 0x0000:0x8000` line is what runs them.

**`seek=1`** in the script skips one 512-byte block, so Stage 2 lands in sector 1. Without it, Stage 2 would overwrite Stage 1.

**`[ORG 0x8000]`** must match the address where Stage 1 puts the code. NASM uses it to work out where `message` will be.

### Experiments

1. Change only Stage 2's message and run the script again.
2. **Break it:** change `[ORG 0x8000]` to `[ORG 0x9000]`. Your message disappears, because the code looks for it at the wrong address.
3. **Break it:** change `dq 1` to `dq 999999`, a sector past the end of the disk. You should see your own error message.

✅ **Checkpoint:** `Stage 2 loaded!` appears. Stage 1 is now finished, and you won't need to change it again.

---

## Episode 3: Enter 32-bit mode

**Goal:** switch the CPU to 32-bit mode and print without the BIOS.

### The idea

Every PC with a BIOS starts in **real mode**, a 16-bit mode that behaves like a PC from about 1980. This keeps very old software working. In real mode you can reach only about 1 MB of memory, and any program can overwrite any other.

**Protected mode** is the 32-bit mode. It reaches 4 GB and adds memory protection. The price is that the BIOS services we have been using stop working, so we must print by ourselves.

| | Real mode | Protected mode |
|---|---|---|
| Register size | 16 bits (`AX`) | 32 bits (`EAX`) |
| Memory | About 1 MB | 4 GB |
| BIOS calls | Work | Don't work |
| How we print | Ask the BIOS | Write to screen memory |

The switch has five steps:

1. Turn on the **A20 line**, so that all memory can be reached.
2. Load the **GDT**, a table that describes memory to the CPU.
3. Set bit 0 of the control register `CR0`.
4. Do a **far jump** into 32-bit code.
5. Load the new data segments and stack.

### Write it

**Replace everything in `bootloader/stage2.asm`**

```asm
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

### Run it

```bash
bash scripts/run-boot.sh
```

Expected: the 16-bit message as before, and then `Stage 2: 32-bit protected mode!` in **green** lower on the screen.

### How it works

**The A20 line.** Early PCs could address only 1 MB, and some old programs relied on addresses wrapping around past that point. Later PCs kept this behaviour behind a switch called A20. We turn it on through port `0x92`.

**The GDT** (Global Descriptor Table) tells the CPU which areas of memory exist and what they are for. We keep it as simple as possible: one entry for code and one for data, both covering all 4 GB. This is called a *flat* memory model. Each entry is 8 bytes, so the code entry is at offset `0x08` and the data entry is at `0x10`. Those offsets are the values we load into the segment registers.

The binary numbers in each entry are switches. In `10011010b`, for example, the bits say "present, highest privilege, code, readable".

**The far jump.** Setting `CR0` turns on protected mode, but the CPU is still using its old code segment. A far jump loads a new one, and from there the CPU reads 32-bit instructions. `[BITS 32]` tells NASM to produce them.

**Screen memory.** In text mode, the screen is a block of memory at `0xB8000`. Each character takes two bytes: the letter, then its colour. A row has 80 characters, so it takes 160 bytes. Write there, and the letter appears.

**Why no `sti`?** Interrupts would need 32-bit handler code, and we haven't written any. We leave them off.

### Experiments

1. Change the colour `0x0A` to `0x1F` (white on blue) or `0x4F` (white on red).
2. Move the message to row 20.
3. **Break it:** put `int 0x10` just after the `pm_start:` label. There is no BIOS service to answer it, so the CPU crashes and QEMU closes. This is called a **triple fault**, and on a real PC it causes a reboot.

✅ **Checkpoint:** the green message appears.

---

## Episode 4: Enter 64-bit mode

**Goal:** reach **long mode**, the 64-bit mode that modern operating systems use.

### The idea

Long mode needs something new: **paging**. With paging, the addresses in your program are *virtual*. The CPU looks each one up in a set of tables to find the real, *physical* address.

Think of the contact list on your phone. You tap a name, and the phone looks up the real number. Paging lets an operating system give every program its own private contact list, so programs cannot reach each other's memory.

We only need the simplest possible tables, where every address maps to itself. This is called an **identity map**. We map the first 2 MB, which covers our code and the screen.

```text
CR3 ──► PML4 table ──► PDPT table ──► PD table ──► 2 MB of memory
        at 0x1000      at 0x2000      at 0x3000    starting at 0
```

### Write it

**Replace everything in `bootloader/stage2.asm`**

```asm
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

### Run it

```bash
bash scripts/run-boot.sh
```

Expected: three messages. The 16-bit one is grey, the 32-bit one is **green**, and the 64-bit one is **yellow**.

### How it works

**`cpuid`** asks the CPU about itself. We check for long mode first, because switching on a CPU that lacks it would crash.

**The page table entries** hold an address and some switches in the same number. The low bits are the switches:

| Entry | Address | Switches |
|---|---|---|
| `0x2003` | `0x2000` | 1 (present) + 2 (writable) |
| `0x3003` | `0x3000` | 1 (present) + 2 (writable) |
| `0x0083` | `0` | 1 (present) + 2 (writable) + `0x80` (this is a 2 MB page) |

**Turning it on.** Each control register does one part:

| Register | What we do | Why |
|---|---|---|
| `CR3` | Store `0x1000` | Says where the first table is |
| `CR4` bit 5 | Set it | Selects the table format long mode needs |
| `EFER` bit 8 | Set it | Allows long mode |
| `CR0` bit 31 | Set it | Turns on paging, which activates long mode |

**One more far jump.** The new GDT entry at `0x18` has its 64-bit switch on. Jumping through it makes the CPU read 64-bit instructions.

### Experiments

1. Print your name on row 16 in 64-bit mode.
2. **Break it:** change `0x0083` to `0x0000`. No memory is mapped now, so the CPU cannot find its next instruction. QEMU closes with a triple fault.
3. Run `bash scripts/run-boot.sh -cpu qemu32`. This virtual CPU is 32-bit only, so you should see your "no 64-bit mode" message.
4. **Give the screen a second address.** Below the line that fills `[0x3000]`, add `mov dword [0x3008], 0x0083`. In the 64-bit code, change `0xB8000` to `0x200000 + 0xB8000`. The yellow message appears in the same place, because both virtual addresses lead to the same physical memory.

✅ **Checkpoint:** you see all three messages. You have taken a CPU from its 1980s startup mode to the mode it runs in today, with code you typed yourself.

---

## Episode 5: Compile the Linux kernel

**Goal:** turn the official Linux source code into a kernel that boots.

### The idea

You have a CPU in 64-bit mode and nothing else: no keyboard, no files, no programs. Writing all that is the job of a **kernel**, the core of an operating system. It manages memory, runs programs, and talks to devices.

From here on, we use the real Linux kernel. We use version **7.4** so that your screen matches this course.

### Step 1: Install the build tools

```bash
sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev \
  cpio xz-utils curl file
```

Check that you have at least 5 GB free:

```bash
df -h ~
```

### Step 2: Download the source code

```bash
mkdir -p ~/kernel-src
```

```bash
cd ~/kernel-src
```

```bash
curl -fLO https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.4.tar.xz
```

```bash
tar -xf linux-7.4.tar.xz
```

```bash
cd linux-7.4
```

### Step 3: Choose the options

The kernel has thousands of options. Start from the standard set for 64-bit PCs:

```bash
make x86_64_defconfig
```

Then make sure the ones we need are on, and give your kernel its own name:

```bash
scripts/config --enable BLK_DEV_INITRD
```

```bash
scripts/config --enable DEVTMPFS
```

```bash
scripts/config --enable SERIAL_8250_CONSOLE
```

```bash
scripts/config --set-str LOCALVERSION "-tiny"
```

```bash
make olddefconfig
```

| Option | Why we need it |
|---|---|
| `BLK_DEV_INITRD` | Lets the kernel load our files from memory (Episode 6) |
| `DEVTMPFS` | Lets the kernel create device files in `/dev` |
| `SERIAL_8250_CONSOLE` | Sends kernel messages to our terminal |
| `LOCALVERSION` | Adds `-tiny` to the version, so you can recognise your kernel |

To look through all the options, install `libncurses-dev` and run `make menuconfig`.

### Step 4: Compile it

```bash
make -j"$(nproc)" bzImage
```

`-j"$(nproc)"` uses all your CPU cores. Expect anything from several minutes to an hour, depending on your computer. It is finished when you see:

```text
Kernel: arch/x86/boot/bzImage is ready
```

If it stops with an error, read the last 20 lines. The usual cause is a missing package. Install it and run the same command again; it continues from where it stopped.

Copy the kernel into your project:

```bash
cp arch/x86/boot/bzImage ~/my-linux/build/
```

Copy one small tool as well. You will use it in Episode 6:

```bash
cp scripts/gen_init_cpio ~/my-linux/build/
```

Go back to your project:

```bash
cd ~/my-linux
```

Check that both files arrived:

```bash
ls build
```

The list must include `bzImage` and `gen_init_cpio`. If one is missing, repeat its copy command from the `linux-7.4` folder.

### Step 5: Boot it

```bash
qemu-system-x86_64 -m 512M -kernel build/bzImage \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

Hundreds of lines scroll past. Near the end is this one:

```text
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
```

🎉 **This is the result we want.** Your kernel started, found the CPU, memory and devices, and then looked for a disk with programs on it. We didn't give it one, so it stopped.

One second later, QEMU closes by itself and you get your normal prompt back. To stop it earlier, press `Ctrl+C`.

### How it works

| Part of the command | Meaning |
|---|---|
| `-m 512M` | Give the virtual PC 512 MB of memory |
| `-kernel` | QEMU loads the kernel itself, so no bootloader is needed yet |
| `-append "..."` | Pass options to the Linux kernel |
| `console=ttyS0` | Tell Linux to print to the serial port |
| `panic=1` | After a panic, wait 1 second and restart |
| `-display none` | Don't open a window |
| `-serial stdio` | Show the serial port in this terminal. `Ctrl+C` stops QEMU. |
| `-no-reboot` | Close QEMU when the virtual PC tries to restart |

**`bzImage`** is the compressed kernel. It unpacks itself in memory when it starts.

### Experiments

1. **Save the messages.** Add ` | tee build/boot.log` to the end of the boot command and run it. Then `grep "Linux version" build/boot.log` finds the line with your username and your compiler's version.
2. **Compare the memory.** Run `grep "Memory:" build/boot.log`. Boot again with `-m 1G` in place of `-m 512M`, and compare.
3. **Name the kernel after yourself.** In the `linux-7.4` folder, set `LOCALVERSION` to `"-yourname"`, then repeat `make olddefconfig`, the compile command and the copy of `bzImage`. This build is much faster, because `make` only rebuilds what changed. Set it back to `"-tiny"` and rebuild before Episode 6.
4. **Break it:** boot with `-m 32M`. The kernel is too big for that, and you see no messages at all. Press `Ctrl+C`.

✅ **Checkpoint:** you see `Linux version 7.4.0-tiny`, then the panic.

---

## Episode 6: Write the first program Linux runs

**Goal:** give the kernel a program to run, and write it yourself.

### The idea

When the kernel has finished starting, it runs exactly one program. That program is **PID 1** (process ID 1), and every other program is started by it or by its children. On Ubuntu it is `systemd`. On your system, it will be your C code.

The kernel needs a place to find that program. We use an **initramfs**: a small archive, a bit like a zip file, that the kernel unpacks into memory and uses as its first filesystem. If it contains a file named `/init`, the kernel runs it as PID 1.

> **The one rule of PID 1:** it must never exit. If it does, the kernel panics.

### Write it

**Create `init/init.c`**

```c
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

Next, list what goes into the archive.

**Create `rootfs/files.txt`**

```text
dir  /dev          0755 0 0
dir  /proc         0755 0 0
dir  /sys          0755 0 0
nod  /dev/console  0600 0 0 c 5 1
file /init         build/init 0755 0 0
```

### Run it

**1. Compile your program:**

```bash
gcc -static -O2 -o build/init init/init.c
```

No output means it worked. Now check the result:

```bash
file build/init
```

The output must include `statically linked`.

**2. Build the archive.** `build/init` is on your computer's disk, and the kernel inside QEMU can't see that disk. So we pack the program into one file that QEMU can hand to the kernel:

```bash
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz
```

`gen_init_cpio` is the tool you copied from the kernel source in Episode 5. It reads your list and packs everything on it. `gzip` compresses the result.

> **Do you see `build/gen_init_cpio: No such file or directory`?** The tool is not in your `build` folder yet. Copy it, then run the command above again:
>
> ```bash
> cp ~/kernel-src/linux-7.4/scripts/gen_init_cpio build/
> ```

Look inside to check it:

```bash
zcat build/initramfs.gz | cpio -itv
```

You should see `dev`, `proc`, `sys`, `dev/console` and `init`.

**3. Boot the kernel with your archive:**

```bash
qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

The kernel's own messages scroll past first. At the end you should see:

```text
==============================
    Welcome to Tiny Linux!
==============================
Kernel: Linux 7.4.0-tiny (x86_64)
I am PID 1
```

🎉 Your kernel is running your program. It waits forever, so press `Ctrl+C` to stop QEMU.

**4. Automate it.** After every change you must compile, pack and boot again. Let a script do all three.

**Create `scripts/run-linux.sh`**

```bash
#!/usr/bin/env bash
# Build /init and the initramfs, then boot them with the kernel.
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -display none -serial stdio -no-reboot
```

From now on, this one command does everything:

```bash
bash scripts/run-linux.sh
```

You should see the same welcome message. Press `Ctrl+C` to stop.

### How it works

**`-static`** puts the C library inside your program. Normally a program loads it from a file such as `/lib/x86_64-linux-gnu/libc.so.6`, but your system has no such file. It has only what is in the list.

**`mount`** attaches a filesystem to a folder. These three are not on any disk. The kernel makes up their contents as you read them:

| Folder | What the kernel shows there |
|---|---|
| `/proc` | Running programs and system information |
| `/sys` | Devices and drivers |
| `/dev` | Files that represent devices |

**`files.txt`** has one item per line. The numbers are the permissions, the owner and the group (`0 0` is root). For `file` lines, the first path is where the file goes in your Linux system and the second is where to find it on your computer.

**`/dev/console`** is where PID 1's `printf` output goes. The kernel opens it before your program starts, so it has to be in the archive already. `c 5 1` is the number Linux uses for the console device.

**The kernel messages** show you everything Linux does while it starts. To hide most of them, add the word `quiet` after `console=ttyS0`.

### Experiments

1. Print how long the system has been running. Open `/proc/uptime` with `fopen` and print what it says.
2. **Break it:** delete the `for (;;) pause();` loop, then run the script. The kernel panics with `Attempted to kill init!`.
3. **Break it:** remove `-static` from the script and run it. The kernel cannot start `/init`, because the library it needs isn't there.

✅ **Checkpoint:** you see `I am PID 1`.

---

## Episode 7: Add a shell

**Goal:** type commands into your own Linux.

### The idea

Your system boots, but you can't do anything with it. You need a **shell**, the program that reads commands, and commands such as `ls` and `cat`.

On Ubuntu, each command is a separate program. Small systems use **BusyBox** instead: one program that contains hundreds of commands. It looks at the name it was started with and acts as that command. BusyBox is used in many home routers and in Alpine Linux.

Your `/init` stays in charge. It will start the shell, wait for it to end, and start a new one.

### Write it

Install a static version of BusyBox:

```bash
sudo apt install -y busybox-static
```

**Replace everything in `init/init.c`**

```c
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

**Replace everything in `rootfs/files.txt`**

```text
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

Your script from Episode 6 needs one change. Its last line now uses `-nographic`, so that `Ctrl+C` goes to the shell inside your Linux instead of stopping QEMU.

**Replace everything in `scripts/run-linux.sh`**

```bash
#!/usr/bin/env bash
# Build /init and the initramfs, then boot them with the kernel.
set -eo pipefail

gcc -static -O2 -o build/init init/init.c
build/gen_init_cpio rootfs/files.txt | gzip > build/initramfs.gz

qemu-system-x86_64 -m 512M -kernel build/bzImage -initrd build/initramfs.gz \
  -append "console=ttyS0 panic=1" -nographic -no-reboot
```

### Run it

```bash
bash scripts/run-linux.sh
```

The kernel messages scroll past, then your welcome message appears, and then a prompt that ends in `#`. If a late kernel message lands on top of the prompt, press `Enter`. Try these commands:

```text
ls /
uname -a
ps
cat /proc/meminfo
echo hello > /tmp/note.txt
cat /tmp/note.txt
poweroff -f
```

`poweroff -f` switches the virtual PC off and closes QEMU. Here `Ctrl+C` does not close QEMU, because it goes to the shell inside your Linux.

🎉 You have a working Linux system, and you know what every part of it does.

### How it works

**`fork` and `exec`** are how Unix systems start every program. `fork` makes a copy of the current process. `exec` replaces a process with a different program. Using both lets PID 1 stay alive while its copy turns into the shell.

**`wait`** pauses PID 1 until a child process ends. If the child was the shell, `start_shell` returns and the loop starts a new one. Processes whose parent has ended are handed over to PID 1, so it cleans those up here too.

**`setsid` and `cttyhack`** connect the shell to your terminal, so that `Ctrl+C` stops the command you are running.

**`slink`** creates a symbolic link. `/bin/sh` points to BusyBox, and `system()` needs it to exist.

**Nothing is saved.** The whole filesystem is in memory, so `/tmp/note.txt` disappears when you switch off.

### Experiments

1. Type `exit`. The shell ends and a new one appears, because of your loop.
2. Run `ps` and find PID 1. It is your program.
3. Write a small C program, compile it with `-static`, add a `file` line for it, and run it inside your Linux.
4. **Read the kernel messages again.** They scroll past quickly at startup, but the kernel keeps them in memory. Run `dmesg` inside your Linux to print them, or `dmesg | more` to read one page at a time (`Space` shows the next page, `q` quits). For a clean start without them, add `quiet` after `console=ttyS0` in `scripts/run-linux.sh`. `dmesg` still works.

✅ **Checkpoint:** you can run `ls /` in your own system.

---

## Episode 8: Make a bootable ISO

**Goal:** put everything in one file that boots in any PC virtual machine.

### The idea

Until now, QEMU loaded the kernel for us with `-kernel`. A normal PC can't do that. It needs a bootloader on the disk, as you learned in Episodes 1 and 2.

We use **GRUB**, the bootloader that Ubuntu uses. It does the same kind of work as your Stage 1 and Stage 2, and it also reads filesystems, shows a menu, and follows the Linux boot protocol.

### Write it

Install GRUB and the ISO tools:

```bash
sudo apt install -y grub-pc-bin grub-common xorriso mtools
```

**Create `rootfs/grub.cfg`**

```text
set timeout=5
set default=0

menuentry "Tiny Linux" {
    linux  /boot/bzImage console=ttyS0 console=tty0
    initrd /boot/initramfs.gz
}
```

**Create `scripts/make-iso.sh`**

```bash
#!/usr/bin/env bash
# Pack the kernel, the initramfs and GRUB into a bootable ISO.
set -e

mkdir -p build/iso/boot/grub
cp build/bzImage build/initramfs.gz build/iso/boot/
cp rootfs/grub.cfg build/iso/boot/grub/

grub-mkrescue -o build/tiny-linux.iso build/iso
```

### Run it

```bash
bash scripts/make-iso.sh
```

```bash
qemu-system-x86_64 -m 512M -cdrom build/tiny-linux.iso -nic none
```

You should see a GRUB menu with **Tiny Linux** on it. Press `Enter` or wait five seconds. The kernel messages scroll past, and then your welcome message and shell appear in the window.

### Try it in VMware or VirtualBox

1. Create a new virtual machine. Choose **Linux**, then an "other 64-bit" type, with 512 MB of memory.
2. Select `tiny-linux.iso` as its CD/DVD image. It is in your home folder, under `my-linux/build`.
3. Set the firmware type to **BIOS**, not UEFI. This ISO contains only the BIOS version of GRUB.
4. Start it.

### How it works

**`grub-mkrescue`** builds a CD image that contains GRUB and everything in `build/iso`. GRUB reads `grub.cfg` to draw its menu.

**The `linux` line** has the same job as `-kernel` and `-append` in QEMU. **The `initrd` line** has the same job as `-initrd`.

**Two `console=` options** send kernel messages to both the serial port and the screen. The last one becomes `/dev/console`, so `tty0`, the screen, must come last for your shell to appear there.

### Experiments

1. Change the menu title and add your name.
2. Add a second `menuentry` with `quiet` at the end of its `linux` line, for a start with fewer kernel messages.

✅ **Checkpoint:** you boot from the GRUB menu to your own shell. You built a Linux system! 🎉

---

## Where to go next

- **Keep files after a reboot:** create a virtual disk, format it as ext4, and mount it from `/init`.
- **Add networking:** give QEMU a network card, and use BusyBox's `ip` and `udhcpc` commands.
- **Shrink the kernel:** turn off options you don't need in `make menuconfig`, and see how small `bzImage` gets.
- **Boot Linux with your own bootloader:** hard, but you have the basics. Start with the [Linux x86 boot protocol](https://docs.kernel.org/arch/x86/boot.html).

Good places to read more:

- [OSDev Wiki](https://wiki.osdev.org/), for Episodes 1–4
- [Linux kernel documentation](https://docs.kernel.org/), for Episodes 5–8
- [Linux From Scratch](https://www.linuxfromscratch.org/), to build a full system from source code

---

## Troubleshooting

Find the **first** step whose output was wrong, and fix that one. Later errors are often only a result of it.

### Any episode

| You see | Likely cause | Fix |
|---|---|---|
| `No such file or directory` | You are in the wrong folder | `cd ~/my-linux` |
| `No such file or directory` | The file named just before the message doesn't exist, or you are in the wrong folder | Run `pwd` to see where you are. Then check that you did the step that creates the file. |
| `is the same as output file` (from `gcc`) | Two commands were pasted as one line | Run each command separately |
| `command not found` | A tool is not installed | Run the `apt install` line in that episode |
| Your change has no effect | The image was not rebuilt | Run the build steps or the script again |
| QEMU opens no window | QEMU's window support is missing, or you are connected over SSH | `sudo apt install qemu-system-gui`, or use the "No window?" command |

### Episodes 1–4: the bootloader

| You see | Likely cause | Fix |
|---|---|---|
| `not a bootable disk` | No `55 aa` at the end of sector 0 | Check with `xxd -s 510 -l 2 build/tiny-disk.img` |
| `TIMES value ... is negative` | The code is too big for its space | Shorten the code or message |
| `Stage 1: disk read failed` | The request form is wrong | Compare `disk_packet` with the course |
| Nothing after `Booting from Hard Disk...` | Stage 2 is in the wrong place | Check `seek=1` and `[ORG 0x8000]` |
| QEMU closes after the 16-bit message | Crash while entering 32-bit mode | Compare the GDT and the far jump |
| QEMU closes after the green message | Crash while entering 64-bit mode | Compare the page tables and control registers |

### Episodes 5–8: Linux

| You see | Likely cause | Fix |
|---|---|---|
| `Unable to mount root fs` | The kernel got no initramfs | Expected in Episode 5. Later, check `-initrd` or the `initrd` line in `grub.cfg`. |
| `gen_init_cpio: No such file or directory` | The tool was not copied into `build/`, or the kernel is another version | Run `cp ~/kernel-src/linux-7.4/scripts/gen_init_cpio build/`. In many older kernels, the tool is `usr/gen_init_cpio`. |
| `No working init found` | `/init` is missing or can't run | `file build/init` must say `statically linked` |
| `Attempted to kill init!` | `/init` exited | Keep its endless loop |
| The kernel boots, but there is no welcome text | Output went to another console | Use `console=ttyS0` with `-serial stdio` or `-nographic`. In `grub.cfg`, put `console=tty0` last. |
| The virtual machine finds no operating system | It uses UEFI | Change its firmware type to BIOS |

### How to leave QEMU

| How it was started | How to leave |
|---|---|
| In a window | Close the window. If it has caught your mouse, press `Ctrl+Alt+G` first. |
| With `-debugcon stdio` or `-serial stdio` | `Ctrl+C` |
| With `-nographic` (Episode 7) | Type `poweroff -f` in your Linux shell, or press `Ctrl+A`, let go, then `X` |
| Nothing works | Open a second terminal and run `pkill -f qemu-system-x86_64`. This closes every running QEMU. |

---

## Glossary

| Word | Meaning |
|---|---|
| **Assembly** | A language where each line is about one CPU instruction |
| **BIOS** | The program built into a PC that starts it up |
| **Boot sector** | The first 512 bytes of a disk |
| **Bootloader** | A program that loads an operating system into memory |
| **BusyBox** | One small program that contains many Linux commands |
| **GDT** | A table that describes memory segments to the CPU |
| **GRUB** | A widely used bootloader for Linux |
| **initramfs** | A small filesystem that the kernel unpacks into memory at startup |
| **Interrupt** | A signal that makes the CPU stop and run other code; `int` triggers one on purpose |
| **ISO** | A file that holds the contents of a CD or DVD |
| **Kernel** | The core of an operating system |
| **LBA** | A way to number disk sectors, starting from 0 |
| **Long mode** | The CPU's 64-bit mode |
| **Paging** | Translating virtual addresses to physical ones using tables |
| **PID** | Process ID, the number of a running program |
| **Protected mode** | The CPU's 32-bit mode |
| **Real mode** | The 16-bit mode a BIOS PC starts in |
| **Register** | A tiny, very fast storage place inside the CPU |
| **Sector** | A 512-byte block on a disk |
| **Shell** | A program that reads and runs your commands |
| **Triple fault** | A crash the CPU can't recover from, which resets the PC |

---

## About this repository

The code in [`linux-os/`](linux-os/) is the finished project after [Episode 8](#episode-8-make-a-bootable-iso). The Medium articles and video scripts are in [`docs/`](docs/). The `build` folder is not included, because the scripts create everything in it. If you clone this repository, use `linux-os/` as your project folder in place of `~/my-linux`, and create any folders from Episode 0 that are missing.

## License

This project uses the [GNU General Public License v3.0](LICENSE).
