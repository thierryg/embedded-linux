/*
 * spixfer.c - full-duplex SPI transfer from user space with spidev.
 *
 * Usage: spixfer /dev/spidev0.0 mode speed-hz byte [byte...]
 *
 * SPI always sends and receives at the same time: the answer to the first byte
 * is received while the second one is sent.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/spi/spidev.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

/* Print the failing operation and exit. */
static void die(const char *what)
{
	fprintf(stderr, "spixfer: %s: %s\n", what, strerror(errno));
	exit(EXIT_FAILURE);
}

int main(int argc, char *argv[])
{
	uint8_t tx[256], rx[256] = { 0 };
	struct spi_ioc_transfer xfer = { .tx_buf = (uintptr_t)tx, .rx_buf = (uintptr_t)rx };
	uint32_t mode, speed;
	int fd, i;

	if (argc < 5 || argc - 4 > (int)sizeof(tx)) {
		fprintf(stderr, "usage: %s device mode speed-hz byte...\n", argv[0]);
		return 2;
	}
	mode = strtoul(argv[2], NULL, 0); /* 0 to 3: CPOL and CPHA */
	speed = strtoul(argv[3], NULL, 0);
	for (i = 4; i < argc; i++)
		tx[i - 4] = strtoul(argv[i], NULL, 0);
	xfer.len = argc - 4;
	xfer.speed_hz = speed;

	fd = open(argv[1], O_RDWR);
	if (fd < 0)
		die(argv[1]);
	/* WR sets a value, RD reads it back: the driver may have adjusted it. */
	if (ioctl(fd, SPI_IOC_WR_MODE32, &mode) < 0)
		die("SPI_IOC_WR_MODE32");
	if (ioctl(fd, SPI_IOC_WR_MAX_SPEED_HZ, &speed) < 0)
		die("SPI_IOC_WR_MAX_SPEED_HZ");
	if (ioctl(fd, SPI_IOC_RD_MODE32, &mode) < 0 ||
	    ioctl(fd, SPI_IOC_RD_MAX_SPEED_HZ, &speed) < 0)
		die("SPI_IOC_RD");
	printf("mode %u, at most %u Hz\n", mode & 3, speed);
	if (ioctl(fd, SPI_IOC_MESSAGE(1), &xfer) < 0)
		die("SPI_IOC_MESSAGE");
	for (i = 0; i < (int)xfer.len; i++)
		printf("sent %02x, received %02x\n", tx[i], rx[i]);
	close(fd);
	return EXIT_SUCCESS;
}
