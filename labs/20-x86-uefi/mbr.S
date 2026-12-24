/*
 * mbr.S - a master boot record in 16-bit assembly (GNU syntax).
 *
 * The BIOS loads the first sector of the disk at 0x7c00 and jumps to it, with the
 * number of the disk in %dl. This program then does what any MBR does:
 *   1. move out of the way, to 0x0600;
 *   2. find the active partition (0x80) in the table at offset 446;
 *   3. load the first sector of this partition at 0x7c00;
 *   4. check its signature and jump to it.
 * It must fit in 446 bytes: the table and the signature 0x55 0xaa follow.
 */
	.code16
	.globl _start
_start:
	cli
	xorw	%ax, %ax
	movw	%ax, %ds
	movw	%ax, %es
	movw	%ax, %ss
	movw	$0x7c00, %sp
	sti
	cld
	movw	$0x7c00, %si		/* copy ourselves to 0x0600 */
	movw	$0x0600, %di
	movw	$256, %cx
	rep movsw
	ljmp	$0, $relocated

relocated:
	movb	%dl, drive
	movw	$msg_mbr, %si
	call	print
	movw	$table, %bx		/* look for the active partition */
	movw	$4, %cx
1:	cmpb	$0x80, (%bx)
	je	found
	addw	$16, %bx
	loop	1b
	movw	$msg_none, %si
	jmp	fail

found:
	movl	8(%bx), %eax		/* first sector (LBA) of the partition */
	movl	%eax, packet_lba
	movb	$0x42, %ah		/* INT 13h, extended read */
	movb	drive, %dl
	movw	$packet, %si
	int	$0x13
	movw	$msg_read, %si
	jc	fail
	cmpw	$0xaa55, 0x7dfe
	movw	$msg_sig, %si
	jne	fail
	movb	drive, %dl
	movw	%bx, %si		/* convention: %si = our table entry */
	ljmp	$0, $0x7c00

/* print: shows the string at %si on the BIOS console. */
print:
	lodsb
	testb	%al, %al
	jz	2f
	movb	$0x0e, %ah
	pushw	%bx
	movw	$7, %bx
	int	$0x10
	popw	%bx
	jmp	print
2:	ret

/* fail: shows the message at %si and stops the processor. */
fail:
	call	print
3:	hlt
	jmp	3b

drive:		.byte 0
msg_mbr:	.asciz "MBR: running at 0x0600\r\n"
msg_none:	.asciz "MBR: no active partition\r\n"
msg_read:	.asciz "MBR: read error\r\n"
msg_sig:	.asciz "MBR: no boot signature\r\n"
	.balign 4
/* disk address packet of INT 13h, function 42h */
packet:		.byte 16, 0
		.word 1			/* one sector */
		.word 0x7c00, 0		/* to 0000:7c00 */
packet_lba:	.long 0, 0

	.org	446			/* the partition table is added by sfdisk */
table:
