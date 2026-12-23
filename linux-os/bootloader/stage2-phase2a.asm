[BITS 16]
[ORG 0x8000]

start:
    xor ax, ax
    mov ds, ax
    cld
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

times 512 - ($ - $$) db 0