// x86_64 Swift calling convention: self is %r13, resilient flags are
// passed by address, the Objective-C block is passed as one pointer.
// Prepend a resilient DispatchQoS value from the stock runtime's getter.
.text
.globl _$s8Dispatch0A8WorkItemC5flags5blockAcA0abC5FlagsV_yyXBtcfc
.p2align 4
_$s8Dispatch0A8WorkItemC5flags5blockAcA0abC5FlagsV_yyXBtcfc:
    pushq %rbp
    movq %rsp, %rbp
    subq $32, %rsp
    movq %rdi, -24(%rbp)
    movq %rsi, -32(%rbp)
    leaq -16(%rbp), %rax
    callq _$s8Dispatch0A3QoSV11unspecifiedACvgZ
    leaq -16(%rbp), %rdi
    movq -24(%rbp), %rsi
    movq -32(%rbp), %rdx
    callq _$s8Dispatch0A8WorkItemC3qos5flags5blockAcA0A3QoSV_AA0abC5FlagsVyyXBtcfc
    leave
    retq
.subsections_via_symbols
