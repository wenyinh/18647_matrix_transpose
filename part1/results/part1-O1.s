	.file	"transpose_baseline.cpp"
	.text
	.globl	_Z9transposePKdPdm
	.type	_Z9transposePKdPdm, @function
_Z9transposePKdPdm:
.LFB12:
	.cfi_startproc
	testq	%rdx, %rdx
	je	.L1
	movq	%rsi, %r9
	leaq	0(,%rdx,8), %r8
	leaq	(%rdi,%r8), %rcx
	leaq	(%rsi,%r8), %rdi
	negq	%rdx
	leaq	0(,%rdx,8), %rsi
	jmp	.L4
.L7:
	addq	$8, %r9
	addq	%r8, %rcx
	cmpq	%rdi, %r9
	je	.L1
.L4:
	leaq	(%rcx,%rsi), %rax
	movq	%r9, %rdx
.L3:
	movsd	(%rax), %xmm0
	movsd	%xmm0, (%rdx)
	addq	$8, %rax
	addq	%r8, %rdx
	cmpq	%rcx, %rax
	jne	.L3
	jmp	.L7
.L1:
	ret
	.cfi_endproc
.LFE12:
	.size	_Z9transposePKdPdm, .-_Z9transposePKdPdm
	.ident	"GCC: (GNU) 8.5.0 20210514 (Red Hat 8.5.0-28)"
	.section	.note.GNU-stack,"",@progbits
