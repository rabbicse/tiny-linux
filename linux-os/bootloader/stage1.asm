[BITS 16]
[ORG 0x7C00]

    jmp 0x0000:start        ; Make sure CS = 0.

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    cld

    mov [boot_drive], dl    ; BIOS gives the boot drive number in DL.

    ; --- Does the BIOS support LBA reads? ---
    mov bx, 0x55AA
    mov ah, 0x41
    mov dl, [boot_drive]
    int 0x13
    jc no_extensions
    cmp bx, 0xAA55
    jne no_extensions
    test cx, 1
    jz no_extensions

    ; --- Read sectors described by disk_packet ---
    mov si, disk_packet
    mov ah, 0x42
    mov dl, [boot_drive]
    int 0x13
    jc read_error

    ; --- Run Stage 2 ---
    mov dl, [boot_drive]
    jmp 0x0000:0x8000

no_extensions:
    mov si, no_ext_msg
    jmp print_error

read_error:
    mov si, read_msg

print_error:
    lodsb
    test al, al
    jz halt
    out 0xE9, al
    mov ah, 0x0E
    mov bx, 0x0007
    push si
    int 0x10
    pop si
    jmp print_error

halt:
    cli
.hang:
    hlt
    jmp .hang

boot_drive db 0
no_ext_msg db 'Stage 1: BIOS LBA reads unavailable', 13, 10, 0
read_msg   db 'Stage 1: disk read failed', 13, 10, 0

align 4, db 0
disk_packet:                ; Disk Address Packet (16 bytes)
    db 0x10                 ; Packet size = 16
    db 0                    ; Reserved
    dw 8                    ; Number of sectors to read
    dw 0x8000               ; Destination offset  } RAM 0000:8000
    dw 0x0000               ; Destination segment }
    dq 1                    ; Start sector: LBA 1

times 510 - ($ - $$) db 0
dw 0xAA55