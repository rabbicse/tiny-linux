[BITS 16]
[ORG 0x8000]

; ======================= 16-bit real mode =======================
start:
    xor ax, ax
    mov ds, ax
    cld

    mov si, msg16
    call print16

    ; Does the CPU support 64-bit long mode?
    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000001
    jb no_long_mode
    mov eax, 0x80000001
    cpuid
    test edx, (1 << 29)         ; bit 29 = long mode
    jz no_long_mode

    ; A20
    in al, 0x92
    or al, 00000010b
    and al, 11111110b
    out 0x92, al

    ; Enter 32-bit protected mode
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

; ============================ GDT ============================
gdt_start:
    dq 0                                ; 0x00 null
gdt_code32:                             ; 0x08 32-bit code
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 11001111b, 0x00
gdt_data:                               ; 0x10 data
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b, 11001111b, 0x00
gdt_code64:                             ; 0x18 64-bit code (L bit = 1)
    dw 0xFFFF, 0x0000
    db 0x00, 10011010b, 10101111b, 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE32_SEG equ gdt_code32 - gdt_start
DATA_SEG   equ gdt_data   - gdt_start
CODE64_SEG equ gdt_code64 - gdt_start

; ===================== 32-bit protected mode =====================
[BITS 32]
pm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x90000

    mov esi, msg32
    mov edi, 0xB8000 + (10 * 160)   ; row 10
    mov ah, 0x0A                    ; light green
    call print_vga32

    ; ---- Page tables at 0x1000, 0x2000, 0x3000 ----
    mov edi, 0x1000
    xor eax, eax
    mov ecx, 3 * 4096 / 4
    rep stosd                       ; zero all three tables

    mov dword [0x1000], 0x2003      ; PML4[0] -> PDPT
    mov dword [0x2000], 0x3003      ; PDPT[0] -> PD
    mov dword [0x3000], 0x0083      ; PD[0]   -> 2 MB page at 0

    ; ---- Long mode on ----
    mov eax, 0x1000
    mov cr3, eax                    ; CR3 = PML4 address

    mov eax, cr4
    or eax, (1 << 5)                ; PAE
    mov cr4, eax

    mov ecx, 0xC0000080             ; EFER
    rdmsr
    or eax, (1 << 8)                ; LME
    wrmsr

    mov eax, cr0
    or eax, (1 << 31)               ; Paging
    mov cr0, eax

    jmp CODE64_SEG:lm_start

; ESI = string, EDI = screen address, AH = colour
print_vga32:
.next:
    lodsb
    test al, al
    jz .done
    out 0xE9, al
    mov [edi], ax
    add edi, 2
    jmp .next
.done:
    mov al, 10
    out 0xE9, al
    ret

; ======================= 64-bit long mode =======================
[BITS 64]
lm_start:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov rsp, 0x90000

    mov rsi, msg64
    mov rdi, 0xB8000 + (12 * 160)   ; row 12
    mov ah, 0x0E                    ; yellow
.next:
    lodsb
    test al, al
    jz .done
    out 0xE9, al
    mov [rdi], ax
    add rdi, 2
    jmp .next
.done:
    mov al, 10
    out 0xE9, al
.hang:
    hlt
    jmp .hang

msg16     db 'Stage 2: 16-bit real mode', 13, 10, 0
msg_no_lm db 'Stage 2: this CPU has no 64-bit long mode', 13, 10, 0
msg32     db 'Stage 2: 32-bit protected mode', 0
msg64     db 'Stage 2: 64-bit long mode! Hello from Mehmet Linux', 0

times 4096 - ($ - $$) db 0