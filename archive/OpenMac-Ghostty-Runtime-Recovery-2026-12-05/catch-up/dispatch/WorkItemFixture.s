// Use the layout and alignment of the pinned guest's stock allocating initializer.
.text
.globl _pd_exercise_work_item
_pd_exercise_work_item:
    pushq %rbp
    movq %rsp, %rbp
    pushq %r13
    subq $24, %rsp
    movq %rdi, -16(%rbp)
    xorl %edi, %edi
    callq _$s8Dispatch0A8WorkItemCMa
    movq %rax, %rdi
    movl $24, %esi
    movl $7, %edx
    callq _swift_allocObject
    movq %rax, %r13
    movq $0, -24(%rbp)
    leaq -24(%rbp), %rdi
    movq -16(%rbp), %rsi
    callq _$s8Dispatch0A8WorkItemC5flags5blockAcA0abC5FlagsV_yyXBtcfc
    movq %rax, %r13
    callq _$s8Dispatch0A8WorkItemC7performyyFTj
    movq %r13, %rdi
    callq _swift_release
    addq $24, %rsp
    popq %r13
    popq %rbp
    retq
