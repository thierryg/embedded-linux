/* SPDX-License-Identifier: GPL-2.0-only WITH Linux-syscall-note */
/*
 * labdev.h - interface of /dev/labdev, shared by the driver and the programs.
 *
 * Only fixed-size types: the layout is then the same for a 32-bit program on a
 * 64-bit kernel.
 */
#ifndef LABDEV_H
#define LABDEV_H

#include <linux/ioctl.h>
#include <linux/types.h>

/* Counters returned by LABDEV_GET_STATS. */
struct labdev_stats {
	__u64 written; /* bytes accepted since the module was loaded */
	__u64 read;    /* bytes delivered */
	__u32 stored;  /* bytes now in the buffer */
	__u32 size;    /* capacity of the buffer */
};

#define LABDEV_MAGIC 'L'
#define LABDEV_CLEAR     _IO(LABDEV_MAGIC, 0)
#define LABDEV_GET_STATS _IOR(LABDEV_MAGIC, 1, struct labdev_stats)

#endif
