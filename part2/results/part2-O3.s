	.build_version macos, 27, 2	sdk_version 27, 2
	.section	__TEXT,__text,regular,pure_instructions
	.globl	__Z9transposeRK9CsrMatrixRS_    ; -- Begin function _Z9transposeRK9CsrMatrixRS_
	.p2align	2
__Z9transposeRK9CsrMatrixRS_:           ; @_Z9transposeRK9CsrMatrixRS_
	.cfi_startproc
; %bb.0:
	ldr	x8, [x1, #8]
	str	wzr, [x8]
	ldr	w14, [x0]
	cmp	w14, #1
	b.lt	LBB0_12
; %bb.1:
	mov	x9, #0                          ; =0x0
	mov	w10, #0                         ; =0x0
	ldr	x11, [x0, #8]
	b	LBB0_3
LBB0_2:                                 ;   in Loop: Header=BB0_3 Depth=1
	add	x9, x9, #1
	str	w10, [x8, x9, lsl #2]
	ldrsw	x14, [x0]
	cmp	x9, x14
	b.ge	LBB0_12
LBB0_3:                                 ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_7 Depth 2
                                        ;       Child Loop BB0_10 Depth 3
	cmp	w14, #1
	b.lt	LBB0_2
; %bb.4:                                ;   in Loop: Header=BB0_3 Depth=1
	mov	x13, #0                         ; =0x0
	ldr	x12, [x0, #32]
	ldr	w2, [x11]
	b	LBB0_7
LBB0_5:                                 ;   in Loop: Header=BB0_7 Depth=2
	ldr	w14, [x0]
LBB0_6:                                 ;   in Loop: Header=BB0_7 Depth=2
	cmp	x13, w14, sxtw
	mov	x2, x15
	b.ge	LBB0_2
LBB0_7:                                 ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_10 Depth 3
	mov	x16, x13
	add	x13, x13, #1
	ldr	w15, [x11, x13, lsl #2]
	cmp	w2, w15
	b.ge	LBB0_6
; %bb.8:                                ;   in Loop: Header=BB0_7 Depth=2
	ldr	x14, [x1, #32]
	ldr	x17, [x0, #56]
	sxtw	x2, w2
	ldr	x3, [x1, #56]
	b	LBB0_10
LBB0_9:                                 ;   in Loop: Header=BB0_10 Depth=3
	add	x2, x2, #1
	cmp	x2, w15, sxtw
	b.ge	LBB0_5
LBB0_10:                                ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_7 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ldr	w4, [x12, x2, lsl #2]
	cmp	x9, x4
	b.ne	LBB0_9
; %bb.11:                               ;   in Loop: Header=BB0_10 Depth=3
	str	w16, [x14, w10, sxtw #2]
	ldr	d0, [x17, x2, lsl #3]
	str	d0, [x3, w10, sxtw #3]
	add	w10, w10, #1
	ldr	w15, [x11, x13, lsl #2]
	b	LBB0_9
LBB0_12:
	ret
	.cfi_endproc
                                        ; -- End function
.subsections_via_symbols
