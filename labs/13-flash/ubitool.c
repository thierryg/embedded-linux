/*
 * ubitool.c - two UBI operations that BusyBox does not offer.
 *
 * Usage: ubitool attach MTD-NUMBER VID-HEADER-OFFSET
 *        ubitool block /dev/ubiX_Y        creates /dev/ubiblockX_Y
 *
 * "attach" is "ubiattach -m N -O offset" of mtd-utils. The ubiattach applet of
 * BusyBox 1.38.0 documents -O but rejects it. "block" is "ubiblock --create":
 * SquashFS needs a block device, and this one is read-only. A kernel with UBI
 * built in does both at boot: ubi.mtd=0,2048 ubi.block=0,rootfs
 */
#include <errno.h>
#include <fcntl.h>
#include <mtd/ubi-user.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>

/* Open a device, run one ioctl, report the result as an exit status. */
static int run(const char *path, unsigned long command, void *request)
{
	int fd = open(path, O_RDWR | O_CLOEXEC);

	if (fd < 0 || ioctl(fd, command, request) < 0) {
		fprintf(stderr, "ubitool: %s: %s\n", path, strerror(errno));
		return EXIT_FAILURE;
	}
	return EXIT_SUCCESS; /* the descriptor is closed at exit */
}

int main(int argc, char *argv[])
{
	/* The reserved fields of both structures must be zero. */
	struct ubi_attach_req attach = { .ubi_num = UBI_DEV_NUM_AUTO };
	struct ubi_blkcreate_req block = { { 0 } };

	if (argc == 4 && !strcmp(argv[1], "attach")) {
		attach.mtd_num = atoi(argv[2]);
		attach.vid_hdr_offset = atoi(argv[3]);
		return run("/dev/ubi_ctrl", UBI_IOCATT, &attach);
	}
	if (argc == 3 && !strcmp(argv[1], "block"))
		return run(argv[2], UBI_IOCVOLCRBLK, &block);
	fprintf(stderr, "usage: %s attach MTD OFFSET | block VOLUME\n", argv[0]);
	return 2;
}
