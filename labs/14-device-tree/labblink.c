// SPDX-License-Identifier: GPL-2.0-only
/*
 * labblink.c - platform driver for the "lab,blinker" node of the overlay.
 *
 * The kernel matches the compatible string of the node with labblink_of_match
 * and calls labblink_probe(). The driver finds its resources by name (a GPIO, a
 * number) without knowing the board. Every resource is "managed" (devm_): it is
 * released by the kernel when probe() fails or when the driver is removed.
 */
#include <linux/device.h>
#include <linux/gpio/consumer.h>
#include <linux/mod_devicetable.h>
#include <linux/module.h>
#include <linux/platform_device.h>
#include <linux/property.h>
#include <linux/workqueue.h>

/* State of one device: there can be several blinkers. */
struct labblink {
	struct gpio_desc *out;
	struct delayed_work work;
	u32 period_ms;
	unsigned int toggles;
	bool level;
};

/* Runs in a kernel thread: toggle the line and plan the next run. */
static void labblink_work(struct work_struct *work)
{
	struct labblink *b = container_of(to_delayed_work(work), struct labblink, work);

	b->level = !b->level;
	b->toggles++;
	gpiod_set_value_cansleep(b->out, b->level);
	schedule_delayed_work(&b->work, msecs_to_jiffies(b->period_ms / 2));
}

/* sysfs attribute "toggles" of the device. */
static ssize_t toggles_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	struct labblink *b = dev_get_drvdata(dev);

	return sysfs_emit(buf, "%u\n", READ_ONCE(b->toggles));
}
static DEVICE_ATTR_RO(toggles);

static struct attribute *labblink_attrs[] = {
	&dev_attr_toggles.attr,
	NULL
};
ATTRIBUTE_GROUPS(labblink);

/* Managed action: stop the work before the memory and the GPIO go away. */
static void labblink_stop(void *data)
{
	struct labblink *b = data;

	cancel_delayed_work_sync(&b->work);
	gpiod_set_value_cansleep(b->out, 0);
}

/* Called once for each matching node of the device tree. */
static int labblink_probe(struct platform_device *pdev)
{
	struct device *dev = &pdev->dev;
	struct labblink *b;
	int ret;

	b = devm_kzalloc(dev, sizeof(*b), GFP_KERNEL);
	if (!b)
		return -ENOMEM;
	/* "out" means the property out-gpios. */
	b->out = devm_gpiod_get(dev, "out", GPIOD_OUT_LOW);
	if (IS_ERR(b->out))
		return dev_err_probe(dev, PTR_ERR(b->out), "no output GPIO\n");
	ret = device_property_read_u32(dev, "period-ms", &b->period_ms);
	if (ret)
		b->period_ms = 1000; /* the property is optional */
	if (b->period_ms < 20)
		return dev_err_probe(dev, -EINVAL, "period-ms is too short\n");

	platform_set_drvdata(pdev, b);
	INIT_DELAYED_WORK(&b->work, labblink_work);
	ret = devm_add_action_or_reset(dev, labblink_stop, b);
	if (ret)
		return ret;
	schedule_delayed_work(&b->work, 0);
	dev_info(dev, "blinking every %u ms\n", b->period_ms);
	return 0;
}

static const struct of_device_id labblink_of_match[] = {
	{ .compatible = "lab,blinker" },
	{ }
};
MODULE_DEVICE_TABLE(of, labblink_of_match);

static struct platform_driver labblink_driver = {
	.probe = labblink_probe,
	.driver = {
		.name = "labblink",
		.of_match_table = labblink_of_match,
		.dev_groups = labblink_groups,
	},
};
module_platform_driver(labblink_driver);

MODULE_AUTHOR("Thierry GAYET");
MODULE_DESCRIPTION("Blinks a GPIO described by the device tree");
MODULE_LICENSE("GPL");
