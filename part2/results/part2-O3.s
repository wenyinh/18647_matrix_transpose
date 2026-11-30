	.file	"transpose_baseline.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposeRK9CsrMatrixRS_
	.type	_Z9transposeRK9CsrMatrixRS_, @function
_Z9transposeRK9CsrMatrixRS_:
.LFB894:
	.cfi_startproc
	pushq	%r14
	.cfi_def_cfa_offset 16
	.cfi_offset 14, -16
	movq	8(%rsi), %r14
	pushq	%r13
	.cfi_def_cfa_offset 24
	.cfi_offset 13, -24
	pushq	%r12
	.cfi_def_cfa_offset 32
	.cfi_offset 12, -32
	pushq	%rbp
	.cfi_def_cfa_offset 40
	.cfi_offset 6, -40
	pushq	%rbx
	.cfi_def_cfa_offset 48
	.cfi_offset 3, -48
	movl	$0, (%r14)
	movl	(%rdi), %ecx
	testl	%ecx, %ecx
	jle	.L1
	movq	8(%rdi), %r12
	movq	%rdi, %rbx
	xorl	%r8d, %r8d
	xorl	%r9d, %r9d
	.p2align 4,,10
	.p2align 3
.L2:
	xorl	%ebp, %ebp
	xorl	%r10d, %r10d
	.p2align 4,,10
	.p2align 3
.L5:
	movslq	(%r12,%rbp), %rax
	addq	$4, %rbp
	leal	1(%r10), %r13d
	leaq	(%r12,%rbp), %rdi
	movl	(%rdi), %edx
	cmpl	%edx, %eax
	jge	.L10
	movq	32(%rbx), %rcx
	.p2align 4,,10
	.p2align 3
.L9:
	cmpl	%r8d, (%rcx,%rax,4)
	je	.L15
	addq	$1, %rax
	cmpl	%eax, %edx
	jg	.L9
.L8:
	movl	(%rbx), %ecx
.L10:
	movl	%r13d, %r10d
	cmpl	%ecx, %r13d
	jl	.L5
	movl	%r9d, 4(%r14,%r8,4)
	movl	(%rbx), %ecx
	addq	$1, %r8
	cmpl	%r8d, %ecx
	jg	.L2
.L1:
	popq	%rbx
	.cfi_remember_state
	.cfi_def_cfa_offset 40
	popq	%rbp
	.cfi_def_cfa_offset 32
	popq	%r12
	.cfi_def_cfa_offset 24
	popq	%r13
	.cfi_def_cfa_offset 16
	popq	%r14
	.cfi_def_cfa_offset 8
	ret
	.p2align 4,,10
	.p2align 3
.L15:
	.cfi_restore_state
	movq	32(%rsi), %r11
	movslq	%r9d, %rdx
	addl	$1, %r9d
	movl	%r10d, (%r11,%rdx,4)
	movq	56(%rbx), %r11
	movsd	(%r11,%rax,8), %xmm0
	movq	56(%rsi), %r11
	addq	$1, %rax
	movsd	%xmm0, (%r11,%rdx,8)
	movl	(%rdi), %edx
	cmpl	%eax, %edx
	jg	.L9
	jmp	.L8
	.cfi_endproc
.LFE894:
	.size	_Z9transposeRK9CsrMatrixRS_, .-_Z9transposeRK9CsrMatrixRS_
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
