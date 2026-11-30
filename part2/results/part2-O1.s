	.file	"transpose_baseline.cpp"
	.text
	.globl	_Z9transposeRK9CsrMatrixRS_
	.type	_Z9transposeRK9CsrMatrixRS_, @function
_Z9transposeRK9CsrMatrixRS_:
.LFB894:
	.cfi_startproc
	movq	8(%rsi), %rax
	movl	$0, (%rax)
	cmpl	$0, (%rdi)
	jle	.L14
	pushq	%r14
	.cfi_def_cfa_offset 16
	.cfi_offset 14, -16
	pushq	%r12
	.cfi_def_cfa_offset 24
	.cfi_offset 12, -24
	pushq	%rbp
	.cfi_def_cfa_offset 32
	.cfi_offset 6, -32
	pushq	%rbx
	.cfi_def_cfa_offset 40
	.cfi_offset 3, -40
	movl	$4, %ebp
	movl	$0, %r9d
	movl	$0, %r10d
	movl	$0, %r12d
	jmp	.L9
.L8:
	movl	%ebx, %r11d
.L5:
	cmpl	%r11d, (%rdi)
	jle	.L3
	movq	8(%rdi), %rcx
	movl	(%rcx,%r8), %edx
	leal	1(%r11), %ebx
	addq	$4, %r8
	movslq	%edx, %rax
	salq	$2, %rax
	cmpl	(%rcx,%r8), %edx
	jl	.L7
	jmp	.L8
.L6:
	addl	$1, %edx
	addq	$4, %rax
	movq	8(%rdi), %rcx
	cmpl	%edx, (%rcx,%r8)
	jle	.L8
.L7:
	movq	32(%rdi), %rcx
	cmpl	%r9d, (%rcx,%rax)
	jne	.L6
	movslq	%r10d, %rcx
	movq	32(%rsi), %r14
	movl	%r11d, (%r14,%rcx,4)
	movq	56(%rdi), %r14
	movsd	(%r14,%rax,2), %xmm0
	movq	56(%rsi), %r14
	movsd	%xmm0, (%r14,%rcx,8)
	addl	$1, %r10d
	jmp	.L6
.L3:
	addl	$1, %r9d
	movq	8(%rsi), %rax
	movl	%r10d, (%rax,%rbp)
	addq	$4, %rbp
	cmpl	%r9d, (%rdi)
	jle	.L17
.L9:
	movl	$0, %r8d
	movl	%r12d, %r11d
	jmp	.L5
.L17:
	popq	%rbx
	.cfi_def_cfa_offset 32
	popq	%rbp
	.cfi_def_cfa_offset 24
	popq	%r12
	.cfi_def_cfa_offset 16
	popq	%r14
	.cfi_def_cfa_offset 8
	ret
.L14:
	.cfi_restore 3
	.cfi_restore 6
	.cfi_restore 12
	.cfi_restore 14
	ret
	.cfi_endproc
.LFE894:
	.size	_Z9transposeRK9CsrMatrixRS_, .-_Z9transposeRK9CsrMatrixRS_
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
