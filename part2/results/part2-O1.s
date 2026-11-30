	.build_version macos, 27, 2	sdk_version 27, 2
	.section	__TEXT,__text,regular,pure_instructions
	.globl	__Z9transposeRK9CsrMatrixRS_    ; -- Begin function _Z9transposeRK9CsrMatrixRS_
	.p2align	2
__Z9transposeRK9CsrMatrixRS_:           ; @_Z9transposeRK9CsrMatrixRS_
	.cfi_startproc
; %bb.0:
	ldr	x8, [x1, #8]
	str	wzr, [x8]
	ldr	w9, [x0]
	cmp	w9, #1
	b.lt	LBB0_11
; %bb.1:
	mov	x9, #0                          ; =0x0
	mov	w10, #0                         ; =0x0
	ldr	x11, [x0, #8]
	b	LBB0_3
LBB0_2:                                 ;   in Loop: Header=BB0_3 Depth=1
	add	x9, x9, #1
	str	w10, [x8, x9, lsl #2]
	ldrsw	x12, [x0]
	cmp	x9, x12
	b.ge	LBB0_11
LBB0_3:                                 ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
                                        ;       Child Loop BB0_9 Depth 3
	ldr	w12, [x0]
	cmp	w12, #1
	b.lt	LBB0_2
; %bb.4:                                ;   in Loop: Header=BB0_3 Depth=1
	mov	x13, #0                         ; =0x0
	ldr	x12, [x0, #32]
	b	LBB0_6
LBB0_5:                                 ;   in Loop: Header=BB0_6 Depth=2
	ldrsw	x14, [x0]
	cmp	x13, x14
	b.ge	LBB0_2
LBB0_6:                                 ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_9 Depth 3
	mov	x14, x13
	ldrsw	x15, [x11, x13, lsl #2]
	add	x13, x13, #1
	ldr	w16, [x11, x13, lsl #2]
	cmp	w15, w16
	b.ge	LBB0_5
; %bb.7:                                ;   in Loop: Header=BB0_6 Depth=2
	ldr	x16, [x1, #32]
	ldr	x17, [x0, #56]
	ldr	x2, [x1, #56]
	b	LBB0_9
LBB0_8:                                 ;   in Loop: Header=BB0_9 Depth=3
	add	x15, x15, #1
	ldrsw	x3, [x11, x13, lsl #2]
	cmp	x15, x3
	b.ge	LBB0_5
LBB0_9:                                 ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ldr	w3, [x12, x15, lsl #2]
	cmp	x9, x3
	b.ne	LBB0_8
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=3
	str	w14, [x16, w10, sxtw #2]
	ldr	d0, [x17, x15, lsl #3]
	str	d0, [x2, w10, sxtw #3]
	add	w10, w10, #1
	b	LBB0_8
LBB0_11:
	ret
	.cfi_endproc
                                        ; -- End function
.subsections_via_symbols
