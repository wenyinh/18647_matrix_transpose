	.build_version macos, 27, 2	sdk_version 27, 2
	.section	__TEXT,__text,regular,pure_instructions
	.globl	__Z9transposePKdPdm             ; -- Begin function _Z9transposePKdPdm
	.p2align	2
__Z9transposePKdPdm:                    ; @_Z9transposePKdPdm
	.cfi_startproc
; %bb.0:
	cbz	x2, LBB0_10
; %bb.1:
	mov	x8, #0                          ; =0x0
	and	x9, x2, #0x7
	and	x10, x2, #0xfffffffffffffff8
	neg	x10, x10
	lsl	x11, x2, #6
	add	x12, x0, #32
	lsl	x13, x2, #3
	b	LBB0_3
LBB0_2:                                 ;   in Loop: Header=BB0_3 Depth=1
	add	x8, x8, #1
	add	x1, x1, #8
	add	x12, x12, x13
	add	x0, x0, x13
	cmp	x8, x2
	b.eq	LBB0_10
LBB0_3:                                 ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
                                        ;     Child Loop BB0_9 Depth 2
	cmp	x2, #8
	b.hs	LBB0_5
; %bb.4:                                ;   in Loop: Header=BB0_3 Depth=1
	mov	x15, #0                         ; =0x0
	cbnz	x9, LBB0_8
	b	LBB0_2
LBB0_5:                                 ;   in Loop: Header=BB0_3 Depth=1
	mov	x14, #0                         ; =0x0
	mov	x15, x12
	mov	x16, x1
LBB0_6:                                 ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldur	d0, [x15, #-32]
	str	d0, [x16]
	ldur	d0, [x15, #-24]
	add	x17, x16, x13
	add	x3, x17, x13
	str	d0, [x17]
	ldur	d0, [x15, #-16]
	str	d0, [x3]
	ldur	d0, [x15, #-8]
	add	x17, x3, x13
	add	x3, x17, x13
	str	d0, [x17]
	ldr	d0, [x15]
	str	d0, [x3]
	ldr	d0, [x15, #8]
	add	x17, x3, x13
	add	x3, x17, x13
	str	d0, [x17]
	ldr	d0, [x15, #16]
	str	d0, [x3]
	ldr	d0, [x15, #24]
	str	d0, [x3, x13]
	sub	x14, x14, #8
	add	x16, x16, x11
	add	x15, x15, #64
	cmp	x10, x14
	b.ne	LBB0_6
; %bb.7:                                ;   in Loop: Header=BB0_3 Depth=1
	neg	x15, x14
	cbz	x9, LBB0_2
LBB0_8:                                 ;   in Loop: Header=BB0_3 Depth=1
	mul	x14, x13, x15
	add	x15, x0, x15, lsl #3
	mov	x16, x9
LBB0_9:                                 ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldr	d0, [x15], #8
	str	d0, [x1, x14]
	add	x14, x14, x13
	subs	x16, x16, #1
	b.ne	LBB0_9
	b	LBB0_2
LBB0_10:
	ret
	.cfi_endproc
                                        ; -- End function
.subsections_via_symbols
