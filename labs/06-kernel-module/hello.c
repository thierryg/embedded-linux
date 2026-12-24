// SPDX-License-Identifier: GPL-2.0-only
/*
 * hello.c - case study 06, part 1: the smallest useful kernel module.
 *
 * insmod hello.ko name=board count=2     prints two lines in the kernel log
 * rmmod hello                            prints a farewell
 */
#define pr_fmt(fmt) KBUILD_MODNAME ": " fmt
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/module.h>

static char *name = "world";
module_param(name, charp, 0444);
MODULE_PARM_DESC(name, "whom to greet");

static unsigned int count = 1;
module_param(count, uint, 0644); /* also writable in /sys/module/hello/parameters */
MODULE_PARM_DESC(count, "number of greetings (at most 10)");

/* Called by insmod. A negative return value refuses the module. */
static int __init hello_init(void)
{
	unsigned int i;

	if (count > 10)
		return -EINVAL;
	for (i = 0; i < count; i++)
		pr_info("hello, %s\n", name);
	return 0;
}

/* Called by rmmod: undo everything that hello_init() did. */
static void __exit hello_exit(void)
{
	pr_info("goodbye, %s\n", name);
}

module_init(hello_init);
module_exit(hello_exit);

MODULE_AUTHOR("Thierry GAYET");
MODULE_DESCRIPTION("Minimal module with parameters");
MODULE_LICENSE("GPL");
