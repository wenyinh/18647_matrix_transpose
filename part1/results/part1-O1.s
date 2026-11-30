	.build_version macos, 27, 2	sdk_version 27, 2
	.section	__TEXT,__text,regular,pure_instructions
	.globl	__Z9transposePKdPdm             ; -- Begin function _Z9transposePKdPdm
	.p2align	2
__Z9transposePKdPdm:                    ; @_Z9transposePKdPdm
	.cfi_startproc
; %bb.0:
	cbz	x2, LBB0_5
; %bb.1:
	mov	x8, #0                          ; =0x0
	lsl	x9, x2, #3
LBB0_2:                                 ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_3 Depth 2
	mov	x10, #0                         ; =0x0
	mov	x11, x1
LBB0_3:                                 ;   Parent Loop BB0_2 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldr	d0, [x0, x10, lsl #3]
	str	d0, [x11]
	add	x10, x10, #1
	add	x11, x11, x9
	cmp	x2, x10
	b.ne	LBB0_3
; %bb.4:                                ;   in Loop: Header=BB0_2 Depth=1
	add	x8, x8, #1
	add	x1, x1, #8
	add	x0, x0, x9
	cmp	x8, x2
	b.ne	LBB0_2
LBB0_5:
	ret
	.cfi_endproc
                                        ; -- End function
.subsections_via_symbols
