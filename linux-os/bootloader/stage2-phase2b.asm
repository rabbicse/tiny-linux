[BITS 16]
[ORG 0x8000]

; ===================== 16-bit part =====================
start:
    xor ax, ax
    mov ds, ax
    cld

    mov si, msg16
    call print16            ; Print with the BIOS while we still can

    ; 1. Enable A20 (fast A20, port 0x92)
    in al, 0x92
    or al, 00000010b        ; bit 1 = A20 on
    and al, 11111110b       ; bit 0 must stay 0 (it resets the PC)
    out 0x92, al

    ; 2. Load the GDT
    cli
    lgdt [gdt_descriptor]

    ; 3. Protected mode on
    mov eax, cr0
    or eax, 1
    mov cr0, eax

    ; 4. Far jump into 32-bit code
    jmp CODE_SEG:pm_start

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

; ===================== GDT =====================
gdt_start:
    dq 0                        ; Null descriptor (required)
gdt_code:                       ; Code: base 0, limit 4 GB
    dw 0xFFFF
    dw 0x0000
    db 0x00
    db 10011010b                ; present, ring 0, code, readable
    db 11001111b                ; 4 KB granularity, 32-bit
    db 0x00
gdt_data:                       ; Data: base 0, limit 4 GB
    dw 0xFFFF
    dw 0x0000
    db 0x00
    db 10010010b                ; present, ring 0, data, writable
    db 11001111b
    db 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE_SEG equ gdt_code - gdt_start   ; 0x08
DATA_SEG equ gdt_data - gdt_start   ; 0x10

; ===================== 32-bit part =====================
[BITS 32]
pm_start:
    ; 5. Data segments and stack
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x90000

    mov esi, msg32
    mov edi, 0xB8000 + (10 * 160)   ; row 10
.next:
    lodsb
    test al, al
    jz .done
    out 0xE9, al
    mov ah, 0x0A                    ; light green
    mov [edi], ax                   ; char + colour
    add edi, 2
    jmp .next
.done:
    mov al, 10
    out 0xE9, al
.hang:
    hlt
    jmp .hang

msg16 db 'Stage 2: 16-bit real mode', 13, 10, 0
msg32 db 'Stage 2: 32-bit protected mode!', 0

times 512 - ($ - $$) db 0