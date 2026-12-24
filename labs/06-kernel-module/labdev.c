// SPDX-License-Identifier: GPL-2.0-only
/*
 * labdev.c - case study 06, part 2: a complete character driver.
 *
 * /dev/labdev is a FIFO of 4096 bytes held by the kernel:
 *   write()  adds bytes, and sleeps while the buffer is full
 *   read()   takes bytes, and sleeps while the buffer is empty
 *   poll(), O_NONBLOCK, and two ioctl() commands (see labdev.h)
 *   /sys/class/misc/labdev/stored shows the number of bytes stored
 *
 * No hardware is involved, but the structure is that of a real driver.
 */
#define pr_fmt(fmt) KBUILD_MODNAME ": " fmt
#include <linux/fs.h>
#include <linux/kfifo.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include <linux/poll.h>
#include <linux/sysfs.h>
#include <linux/uaccess.h>
#include <linux/wait.h>

#include "labdev.h"

#define LABDEV_SIZE 4096 /* a power of two, required by kfifo */

static DEFINE_KFIFO(fifo, u8, LABDEV_SIZE);
static DEFINE_MUTEX(lock); /* protects fifo and the two counters */
static DECLARE_WAIT_QUEUE_HEAD(readers);
static DECLARE_WAIT_QUEUE_HEAD(writers);
static u64 total_written, total_read;

/* read(): wait for data, copy it to user space, wake up the writers. */
static ssize_t labdev_read(struct file *file, char __user *buf, size_t len, loff_t *pos)
{
	unsigned int copied;
	int ret;

	if (!len)
		return 0;
	if (mutex_lock_interruptible(&lock))
		return -ERESTARTSYS;
	while (kfifo_is_empty(&fifo)) {
		mutex_unlock(&lock);
		if (file->f_flags & O_NONBLOCK)
			return -EAGAIN;
		if (wait_event_interruptible(readers, !kfifo_is_empty(&fifo)))
			return -ERESTARTSYS; /* a signal arrived */
		/* Another reader may have been faster: test again, locked. */
		if (mutex_lock_interruptible(&lock))
			return -ERESTARTSYS;
	}
	ret = kfifo_to_user(&fifo, buf, len, &copied);
	total_read += copied;
	mutex_unlock(&lock);
	wake_up_interruptible(&writers);
	return ret ? ret : copied;
}

/* write(): wait for room, copy from user space, wake up the readers. */
static ssize_t labdev_write(struct file *file, const char __user *buf, size_t len, loff_t *pos)
{
	unsigned int copied;
	int ret;

	if (!len)
		return 0;
	if (mutex_lock_interruptible(&lock))
		return -ERESTARTSYS;
	while (kfifo_is_full(&fifo)) {
		mutex_unlock(&lock);
		if (file->f_flags & O_NONBLOCK)
			return -EAGAIN;
		if (wait_event_interruptible(writers, !kfifo_is_full(&fifo)))
			return -ERESTARTSYS;
		if (mutex_lock_interruptible(&lock))
			return -ERESTARTSYS;
	}
	ret = kfifo_from_user(&fifo, buf, len, &copied);
	total_written += copied;
	mutex_unlock(&lock);
	wake_up_interruptible(&readers);
	return ret ? ret : copied; /* may be less than len: a short write */
}

/* poll(): tell which operations would not sleep. */
static __poll_t labdev_poll(struct file *file, poll_table *wait)
{
	__poll_t mask = 0;

	poll_wait(file, &readers, wait);
	poll_wait(file, &writers, wait);
	mutex_lock(&lock);
	if (!kfifo_is_empty(&fifo))
		mask |= EPOLLIN | EPOLLRDNORM;
	if (!kfifo_is_full(&fifo))
		mask |= EPOLLOUT | EPOLLWRNORM;
	mutex_unlock(&lock);
	return mask;
}

/* ioctl(): the operations that are neither read nor write. */
static long labdev_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct labdev_stats stats = { .size = LABDEV_SIZE };

	switch (cmd) {
	case LABDEV_CLEAR:
		mutex_lock(&lock);
		kfifo_reset(&fifo);
		mutex_unlock(&lock);
		wake_up_interruptible(&writers);
		return 0;
	case LABDEV_GET_STATS:
		mutex_lock(&lock);
		stats.written = total_written;
		stats.read = total_read;
		stats.stored = kfifo_len(&fifo);
		mutex_unlock(&lock);
		/* Never dereference a user pointer directly. */
		return copy_to_user((void __user *)arg, &stats, sizeof(stats)) ? -EFAULT : 0;
	default:
		return -ENOTTY; /* the conventional "unknown ioctl" */
	}
}

/* sysfs attribute: cat /sys/class/misc/labdev/stored */
static ssize_t stored_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	unsigned int n;

	mutex_lock(&lock);
	n = kfifo_len(&fifo);
	mutex_unlock(&lock);
	return sysfs_emit(buf, "%u\n", n);
}
static DEVICE_ATTR_RO(stored);

static struct attribute *labdev_attrs[] = {
	&dev_attr_stored.attr,
	NULL
};
ATTRIBUTE_GROUPS(labdev);

static const struct file_operations labdev_fops = {
	.owner = THIS_MODULE, /* no rmmod while the device is open */
	.read = labdev_read,
	.write = labdev_write,
	.poll = labdev_poll,
	.unlocked_ioctl = labdev_ioctl,
	.compat_ioctl = compat_ptr_ioctl,
	.llseek = noop_llseek,
};

static struct miscdevice labdev_device = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "labdev",
	.fops = &labdev_fops,
	.groups = labdev_groups,
	.mode = 0660,
};

/* Registration creates /dev/labdev (devtmpfs) and the sysfs directory. */
module_misc_device(labdev_device);

MODULE_AUTHOR("Thierry GAYET");
MODULE_DESCRIPTION("FIFO character device for the labs");
MODULE_LICENSE("GPL");
