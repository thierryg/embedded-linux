/*
 * vbr.S - the boot sector of a partition (volume boot record).
 *
 * A real one contains the first stage of a boot loader, which loads the next
 * stages. This one only shows that the MBR found it.
 */
	.code16
	.globl _start
_start:
	movw	$msg, %si
1:	lodsb
	testb	%al, %al
	jz	2f
	movb	$0x0e, %ah
	movw	$7, %bx
	int	$0x10
	jmp	1b
2:	hlt
	jmp	2b
msg:	.asciz "VBR: started from the active partition\r\n"
	.org	510
	.word	0xaa55
