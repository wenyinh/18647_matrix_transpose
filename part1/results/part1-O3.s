	.file	"transpose_baseline.cpp"
	.text
	.p2align 4,,15
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB12:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L21
	leaq	-1(%rdx), %rax
	pushq	%r15
	.cfi_def_cfa_offset 16
	.cfi_offset 15, -16
	leaq	0(,%rdx,8), %r8
	movq	%rdx, %r15
	pushq	%r14
	.cfi_def_cfa_offset 24
	.cfi_offset 14, -24
	movq	%rax, %rcx
	leaq	(%rdi,%r8), %r14
	pushq	%r13
	.cfi_def_cfa_offset 32
	.cfi_offset 13, -32
	imulq	%r8, %rcx
	movq	%rdi, %r13
	pushq	%r12
	.cfi_def_cfa_offset 40
	.cfi_offset 12, -40
	movq	%rdx, %r12
	pushq	%rbp
	.cfi_def_cfa_offset 48
	.cfi_offset 6, -48
	pushq	%rbx
	.cfi_def_cfa_offset 56
	.cfi_offset 3, -56
	movq	%rax, -24(%rsp)
	xorl	%eax, %eax
	testq	%r8, %r8
	movq	%rax, %rbx
	cmovns	%rcx, %rax
	cmovs	%rcx, %rbx
	salq	$4, %r12
	xorl	%r10d, %r10d
	movq	%rax, -32(%rsp)
	movq	%rdx, %rax
	xorl	%ebp, %ebp
	xorl	%r9d, %r9d
	movq	%rbx, -40(%rsp)
	shrq	%rax
	movq	%rdx, %rbx
	salq	$4, %rax
	andq	$-2, %rbx
	movq	%rax, -16(%rsp)
	imulq	%rbx, %r15
	.p2align 4,,10
	.p2align 3
.L8:
	movq	-40(%rsp), %rax
	leaq	-8(%r14), %rcx
	addq	%rbp, %rax
	addq	%rsi, %rax
	cmpq	%rcx, %rax
	movq	-32(%rsp), %rax
	seta	%cl
	addq	%rbp, %rax
	addq	%rsi, %rax
	cmpq	%r13, %rax
	setb	%al
	orb	%al, %cl
	leaq	(%rsi,%rbp), %rcx
	je	.L3
	cmpq	$22, -24(%rsp)
	jbe	.L3
	movq	-16(%rsp), %rax
	leaq	(%rax,%r13), %r11
	movq	%r13, %rax
	.p2align 4,,10
	.p2align 3
.L4:
	movupd	(%rax), %xmm0
	addq	$16, %rax
	movlpd	%xmm0, (%rcx)
	movhpd	%xmm0, (%rcx,%r8)
	addq	%r12, %rcx
	cmpq	%r11, %rax
	jne	.L4
	cmpq	%rbx, %rdx
	je	.L6
	leaq	(%rbx,%r10), %rax
	movsd	(%rdi,%rax,8), %xmm0
	leaq	(%r9,%r15), %rax
	movsd	%xmm0, (%rsi,%rax,8)
.L6:
	addq	$1, %r9
	addq	$8, %rbp
	addq	%r8, %r14
	addq	%r8, %r13
	addq	%rdx, %r10
	cmpq	%r9, %rdx
	jne	.L8
	popq	%rbx
	.cfi_remember_state
	.cfi_def_cfa_offset 48
	popq	%rbp
	.cfi_def_cfa_offset 40
	popq	%r12
	.cfi_def_cfa_offset 32
	popq	%r13
	.cfi_def_cfa_offset 24
	popq	%r14
	.cfi_def_cfa_offset 16
	popq	%r15
	.cfi_def_cfa_offset 8
	ret
	.p2align 4,,10
	.p2align 3
.L3:
	.cfi_restore_state
	movq	%r13, %rax
	.p2align 4,,10
	.p2align 3
.L7:
	movsd	(%rax), %xmm0
	addq	$8, %rax
	movsd	%xmm0, (%rcx)
	addq	%r8, %rcx
	cmpq	%r14, %rax
	jne	.L7
	jmp	.L6
.L21:
	.cfi_def_cfa_offset 8
	.cfi_restore 3
	.cfi_restore 6
	.cfi_restore 12
	.cfi_restore 13
	.cfi_restore 14
	.cfi_restore 15
	ret
	.cfi_endproc
.LFE12:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
