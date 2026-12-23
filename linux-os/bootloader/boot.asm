[BITS 16]
[ORG 0x7C00]

start:
    ; Set up our own data segments and stack.
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    cld

    mov si, message

print_next:
    lodsb               ; Read byte at DS:SI into AL, then advance SI.
    test al, al
    jz halt             ; A zero byte marks the end of the string.

    out 0xE9, al        ; Optional: copy to QEMU debug console.

    mov ah, 0x0E        ; BIOS function: print one character.
    mov bx, 0x0007      ; Page 0, colour 7.
    push si
    int 0x10            ; Call BIOS: print the character in AL.
    pop si
    jmp print_next

halt:
    cli
.hang:
    hlt
    jmp .hang

message db 'Welcome to Tiny Linux!', 13, 10, 0

times 510 - ($ - $$) db 0
dw 0xAA55