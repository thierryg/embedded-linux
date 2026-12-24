/*
 * gpiowatch.c - GPIO lines from user space with the character device (uAPI v2).
 *
 * Usage: gpiowatch /dev/gpiochipN output-line input-line count
 *
 * Drives the output line high, waits for "count" edges on the input line and
 * prints each one with its kernel time stamp. This interface replaces
 * /sys/class/gpio, which is deprecated. The libgpiod library wraps it.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/gpio.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

/* Reserve one line and return its file descriptor. */
static int request_line(int chip, unsigned int offset, unsigned long long flags)
{
	struct gpio_v2_line_request req = {
		.offsets = { offset },
		.num_lines = 1,
		.consumer = "gpiowatch",
		.config.flags = flags,
	};

	if (ioctl(chip, GPIO_V2_GET_LINE_IOCTL, &req) < 0) {
		fprintf(stderr, "gpiowatch: line %u: %s\n", offset, strerror(errno));
		exit(EXIT_FAILURE);
	}
	return req.fd;
}

int main(int argc, char *argv[])
{
	struct gpio_v2_line_values high = { .bits = 1, .mask = 1 };
	struct gpio_v2_line_event event;
	struct gpiochip_info info;
	struct pollfd p = { .events = POLLIN };
	int chip, out, count;

	if (argc != 5) {
		fprintf(stderr, "usage: %s chip output-line input-line count\n", argv[0]);
		return 2;
	}
	chip = open(argv[1], O_RDWR | O_CLOEXEC);
	if (chip < 0 || ioctl(chip, GPIO_GET_CHIPINFO_IOCTL, &info) < 0) {
		perror(argv[1]);
		return EXIT_FAILURE;
	}
	printf("%s [%s], %u lines\n", info.name, info.label, info.lines);

	out = request_line(chip, atoi(argv[2]), GPIO_V2_LINE_FLAG_OUTPUT);
	if (ioctl(out, GPIO_V2_LINE_SET_VALUES_IOCTL, &high) < 0)
		perror("GPIO_V2_LINE_SET_VALUES_IOCTL");
	p.fd = request_line(chip, atoi(argv[3]), GPIO_V2_LINE_FLAG_INPUT |
			    GPIO_V2_LINE_FLAG_EDGE_RISING | GPIO_V2_LINE_FLAG_EDGE_FALLING);
	printf("waiting\n");
	fflush(stdout);
	for (count = atoi(argv[4]); count > 0; count--) {
		if (poll(&p, 1, 5000) <= 0) {
			fprintf(stderr, "gpiowatch: no edge during 5 s\n");
			return EXIT_FAILURE;
		}
		if (read(p.fd, &event, sizeof(event)) != sizeof(event))
			return EXIT_FAILURE;
		printf("%s edge at %llu.%09llu s\n",
		       event.id == GPIO_V2_LINE_EVENT_RISING_EDGE ? "rising" : "falling",
		       (unsigned long long)event.timestamp_ns / 1000000000,
		       (unsigned long long)event.timestamp_ns % 1000000000);
	}
	return EXIT_SUCCESS; /* the lines are released when the program ends */
}
