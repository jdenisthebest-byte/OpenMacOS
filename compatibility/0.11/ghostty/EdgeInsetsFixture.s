.section __TEXT,__text,regular,pure_instructions
.globl _main
.p2align 4
_main:
    pushq %rbp
    movq %rsp, %rbp
    movsd expected(%rip), %xmm0
    xorl %eax, %eax
    callq _$s7SwiftUI10EdgeInsetsV4_allAC12CoreGraphics7CGFloatV_tcfC
    movq expected(%rip), %rdx
    movq %xmm0, %rax
    cmpq %rdx, %rax
    jne failed
    movq %xmm1, %rax
    cmpq %rdx, %rax
    jne failed
    movq %xmm2, %rax
    cmpq %rdx, %rax
    jne failed
    movq %xmm3, %rax
    cmpq %rdx, %rax
    jne failed
    leaq proof(%rip), %rdi
    callq _puts
    xorl %eax, %eax
    popq %rbp
    retq
failed:
    movl $1, %eax
    popq %rbp
    retq

.section __TEXT,__const
.p2align 3
expected:
    .quad 0x3ff4000000000000

.section __TEXT,__cstring,cstring_literals
proof:
    .asciz "OPENMAC_EDGE_INSETS_ABI_PASS"
