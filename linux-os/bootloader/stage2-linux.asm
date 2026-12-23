[BITS 16]
[ORG 0x8000]

; The script passes in KERNEL_LBA, KERNEL_SECTORS, INITRD_LBA and INITRD_BYTES.

SETUP_SEG    equ 0x1000         ; The kernel's 16-bit part goes to 0x10000.
BUFFER_SEG   equ 0x2000         ; Each piece lands at 0x20000 first.
CMDLINE      equ 0xE000         ; Our options for Linux go to 0x1E000.
KERNEL_ADDR  equ 0x100000       ; The rest of the kernel goes to 1 MB.
INITRD_ADDR  equ 0x8000000      ; The archive goes to 128 MB.
PIECE        equ 64             ; Load 64 sectors (32 KB) at a time.

start:
    mov [drive], dl             ; The BIOS drive number, from Stage 1

    ; 1. Load the kernel's 16-bit part. It never needs more than 65 sectors.
    mov si, msg_kernel
    call print
    mov word [packet.count], 65
    mov word [packet.segment], SETUP_SEG
    mov dword [packet.lba], KERNEL_LBA
    call read_disk

    mov ax, SETUP_SEG
    mov es, ax
    mov si, msg_no_kernel
    cmp dword [es:0x202], 'HdrS'    ; Every Linux kernel has this mark.
    jne fail

    ; 2. Load the rest of the kernel to 1 MB.
    movzx eax, byte [es:0x1F1]      ; Length of the 16-bit part, minus 1
    inc eax
    mov dword [left], KERNEL_SECTORS
    sub [left], eax
    add eax, KERNEL_LBA
    mov [packet.lba], eax
    mov dword [dest], KERNEL_ADDR
    call load_high

    ; 3. Load the archive to 128 MB.
    mov si, msg_initrd
    call print
    mov dword [left], (INITRD_BYTES + 511) / 512
    mov dword [packet.lba], INITRD_LBA
    mov dword [dest], INITRD_ADDR
    call load_high

    ; 4. Fill in the kernel's settings table.
    mov ax, SETUP_SEG
    mov es, ax
    mov byte  [es:0x210], 0xFF          ; "I am an unknown bootloader."
    or  byte  [es:0x211], 0x80          ; "You may use the memory..."
    mov word  [es:0x224], CMDLINE - 0x200   ; "...up to this point."
    mov dword [es:0x218], INITRD_ADDR   ; Where the archive is
    mov dword [es:0x21C], INITRD_BYTES  ; How long it is
    mov dword [es:0x228], SETUP_SEG * 16 + CMDLINE  ; Where our options are

    mov si, cmdline                     ; Copy the options there.
    mov di, CMDLINE
    mov cx, cmdline_end - cmdline
    rep movsb

    mov si, msg_jump
    call print

    ; 5. Jump into the kernel.
    cli
    mov ax, SETUP_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov sp, CMDLINE
    jmp (SETUP_SEG + 0x20):0            ; Skip the first 512 bytes.

; Load [left] sectors to the high address [dest], one piece at a time.
load_high:
    mov word [packet.segment], BUFFER_SEG
.next:
    mov eax, [left]
    test eax, eax
    jz .done
    cmp eax, PIECE
    jbe .size_ok
    mov eax, PIECE
.size_ok:
    mov [packet.count], ax
    mov [size], eax
    call read_disk              ; Disk -> buffer

    mov eax, [dest]             ; Write the address into the copy table.
    mov [copy_to.low], ax
    shr eax, 16
    mov [copy_to.middle], al
    mov [copy_to.high], ah

    xor ax, ax                  ; Buffer -> high memory
    mov es, ax
    mov si, copy_table
    mov cx, [size]
    shl cx, 8                   ; 1 sector = 256 words
    mov ah, 0x87                ; BIOS function 0x87: copy to high memory
    int 0x15
    mov si, msg_copy_error
    jc fail

    mov eax, [size]             ; Move on to the next piece.
    sub [left], eax
    add [packet.lba], eax
    shl eax, 9                  ; 1 sector = 512 bytes
    add [dest], eax

    mov si, msg_dot
    call print
    jmp .next
.done:
    ret

read_disk:
    mov si, packet
    mov ah, 0x42
    mov dl, [drive]
    int 0x13
    mov si, msg_disk_error
    jc fail
    ret

fail:                           ; Print the message in SI and stop.
    call print
.hang:
    cli
    hlt
    jmp .hang

print:
    lodsb
    test al, al
    jz .done
    out 0xE9, al
    mov ah, 0x0E
    mov bx, 0x0007
    push si
    int 0x10
    pop si
    jmp print
.done:
    ret

cmdline db 'console=ttyS0 console=tty0', 0
cmdline_end:

msg_kernel     db 'Loading the kernel', 0
msg_initrd     db 13, 10, 'Loading the archive', 0
msg_jump       db 13, 10, 'Starting Linux!', 13, 10, 0
msg_dot        db '.', 0
msg_no_kernel  db 13, 10, 'Stage 2: no Linux kernel found', 13, 10, 0
msg_disk_error db 13, 10, 'Stage 2: disk read failed', 13, 10, 0
msg_copy_error db 13, 10, 'Stage 2: copy to high memory failed', 13, 10, 0

drive db 0
left  dd 0                      ; Sectors still to load
size  dd 0                      ; Sectors in this piece
dest  dd 0                      ; Where this piece goes

align 4, db 0
packet:                         ; The request form from Episode 2
    db 0x10, 0
.count:   dw 0
.offset:  dw 0
.segment: dw 0
.lba:     dq 0

align 8, db 0
copy_table:                     ; A small GDT for BIOS function 0x87
    dq 0, 0                     ; Used by the BIOS
    dw 0xFFFF, 0x0000           ; Copy from: 0x20000, our buffer
    db 0x02, 10010011b, 0, 0
copy_to:                        ; Copy to: filled in by load_high
    dw 0xFFFF
.low:    dw 0
.middle: db 0
    db 10010011b, 0
.high:   db 0
    dq 0, 0                     ; Used by the BIOS

times 4096 - ($ - $$) db 0
