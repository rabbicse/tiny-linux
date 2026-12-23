# Your PC will run any 512 bytes you give it. Let's write them.

*Build your own Linux from scratch, Episode 1: a program that runs with no operating system*

Every program you have written so far had help. When you call `printf`, an operating system finds the screen, manages the memory and draws the text.

Today we remove all of that. We will write a program that runs on a bare PC, with no Linux, no Windows and no C library. It is exactly 512 bytes long, and it prints one line:

![The virtual PC showing the text Welcome to Tiny Linux](boot-screen.png)

This is the first episode of a series where we build a small Linux system step by step. By the end, you will boot a kernel you compiled yourself and type commands into your own shell. It all starts with these 512 bytes.

You need a 64-bit Intel or AMD PC with Ubuntu Desktop. You don't need to know assembly language. I will explain every line that matters.

## What happens when you press the power button

When a classic PC starts, there is no operating system in memory yet. The CPU first runs the **BIOS**, a small program stored on the motherboard.

The BIOS doesn't know what Linux is. It follows a simple rule:

1. Read the first 512 bytes of the disk. This block is called the **boot sector**.
2. Check that the last two bytes are `55 aa`. This is the **boot signature**.
3. Copy the 512 bytes into memory at address `0x7C00`.
4. Jump there and run whatever it finds.

The BIOS never checks who wrote those bytes. If they are yours, the PC runs your code.

(Most new PCs use a newer system called UEFI, which works differently. Our virtual PC uses a BIOS, and it's the easiest place to learn.)

## Set up your tools

We need three tools. **NASM** turns assembly code into raw bytes. **QEMU** is a virtual PC, so we never have to restart the real one. **Vim** is our editor.

Open a terminal with `Ctrl+Alt+T` and run:

```
sudo apt update
sudo apt install -y nasm qemu-system-x86 qemu-system-gui xxd vim
```

Then create a project folder:

```
mkdir -p ~/my-linux
cd ~/my-linux
mkdir -p bootloader build
```

## Write the boot sector

Open a new file:

```
vim bootloader/boot.asm
```

Press `i` to start typing, and enter this code:

```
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

To save and quit, press `Esc`, type `:wq` and press `Enter`.

It looks like a lot, but there are only four parts.

### Part 1: Get ready

The lines from `cli` to `cld` prepare the CPU. The BIOS doesn't promise what most registers contain, so we set the ones we need.

A **register** is a tiny storage box inside the CPU. `AX` is one, and `AH` and `AL` are its two halves. In 16-bit mode, the CPU also adds a value called a *segment* to every address. We set the segments to 0, so that an address means exactly what it says.

### Part 2: Print the message

If you know some C, the loop does this:

```
while (*si != 0) {
    bios_print(*si);
    si++;
}
```

`lodsb` reads one letter and moves to the next. If the letter is zero, we are done. Otherwise, `int 0x10` asks the BIOS to print it.

You can think of `int 0x10` as a function call into a library that lives on the motherboard. The number in `AH` chooses the function, and `0x0E` means "print one character".

### Part 3: Stop

There is no operating system to return to. If we did nothing here, the CPU would carry on and try to run our message as if it were code. So we put the CPU to sleep with `hlt`, in a loop that never ends.

### Part 4: Make it exactly 512 bytes

`$` means "here" and `$$` means "the start". So `510 - ($ - $$)` is the number of bytes still empty, and `times` fills them with zeros.

The last line adds the boot signature. We write `0xAA55`, but it is stored as `55 aa`, because PCs store the smallest byte first.

## Build it

Turn the code into raw bytes:

```
nasm -f bin bootloader/boot.asm -o build/boot.bin
```

No output means it worked. Now check the size and the last two bytes:

```
stat -c '%s bytes' build/boot.bin
xxd -s 510 build/boot.bin
```

You should see this:

```
512 bytes
000001fe: 55aa                                     U.
```

## Put it on a disk

Our virtual PC needs a hard disk, and an ordinary file can act as one:

```
truncate -s 16M build/tiny-disk.img
dd if=build/boot.bin of=build/tiny-disk.img conv=notrunc
```

The first command creates an empty 16 MiB disk. The second copies our 512 bytes to the start of it. `conv=notrunc` keeps the rest of the disk in place.

**Be careful with `dd`.** Always check that `of=` is your `.img` file. If you point it at a real disk, it erases that disk.

## Switch it on

```
qemu-system-x86_64 -drive format=raw,file=build/tiny-disk.img -nic none
```

A window opens, the BIOS prints a few lines, and then:

```
Booting from Hard Disk...
Welcome to Tiny Linux!
```

That line came from you. There is no operating system in that window: only a BIOS and your 512 bytes.

Close the window to switch the virtual PC off.

## Now break it

You understand something better once you have seen it fail. After each change, run the `nasm`, `dd` and `qemu` commands again.

**Remove the signature.** Change `0xAA55` to `0x0000`. The code is still there, but the BIOS refuses to run it:

```
Boot failed: not a bootable disk
```

Those two bytes are the only difference between a disk that boots and one that doesn't.

**Write too much.** Put the signature back, then make your message 600 letters long. This time NASM stops with an error saying that the `TIMES` value is negative. We asked it to fill the empty space, and there is less than none left.

**Make it yours.** Change the message to your own name, and boot a PC that greets you.

## What's next

The second experiment shows a real problem. 512 bytes is tiny, and an operating system needs far more. But the BIOS loads only one sector, so how does anything bigger ever start?

In Episode 2, our 512 bytes will load a second, larger program from the disk. This is called a two-stage bootloader, and it's an idea real bootloaders use too.

The full course is on GitHub: [github.com/rabbicse/tiny-linux](https://github.com/rabbicse/tiny-linux)

If you got it working, tell me in the comments what your PC says when it boots.
