/*
 * i2ctemp.c - read an LM75 temperature sensor from user space with i2c-dev.
 *
 * Usage: i2ctemp /dev/i2c-0 0x48
 *
 * The register is read with a combined transaction (write the register number,
 * repeated start, read two bytes) when the adapter can do it, otherwise with the
 * equivalent SMBus command.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/i2c-dev.h>
#include <linux/i2c.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

/* Print the failing operation and exit. */
static void die(const char *what)
{
	fprintf(stderr, "i2ctemp: %s: %s\n", what, strerror(errno));
	exit(EXIT_FAILURE);
}

/* Read a big-endian 16-bit register with raw I2C messages. */
static int read_i2c(int fd, int address, uint8_t reg)
{
	uint8_t data[2];
	struct i2c_msg msgs[2] = {
		{ .addr = address, .flags = 0, .len = 1, .buf = &reg },
		{ .addr = address, .flags = I2C_M_RD, .len = 2, .buf = data },
	};
	struct i2c_rdwr_ioctl_data rdwr = { .msgs = msgs, .nmsgs = 2 };

	if (ioctl(fd, I2C_RDWR, &rdwr) < 0)
		die("I2C_RDWR");
	return data[0] << 8 | data[1];
}

/* The same with an SMBus "read word"; SMBus sends the low byte first. */
static int read_smbus(int fd, int address, uint8_t reg)
{
	union i2c_smbus_data data;
	struct i2c_smbus_ioctl_data args = {
		.read_write = I2C_SMBUS_READ,
		.command = reg,
		.size = I2C_SMBUS_WORD_DATA,
		.data = &data,
	};

	/* I2C_SLAVE fails with EBUSY when a kernel driver owns the device;
	 * I2C_SLAVE_FORCE would ignore that, and break the driver. */
	if (ioctl(fd, I2C_SLAVE, address) < 0)
		die("I2C_SLAVE");
	if (ioctl(fd, I2C_SMBUS, &args) < 0)
		die("I2C_SMBUS");
	return (data.word & 0xff) << 8 | data.word >> 8;
}

int main(int argc, char *argv[])
{
	unsigned long funcs;
	int fd, address;
	int16_t raw;

	if (argc != 3) {
		fprintf(stderr, "usage: %s /dev/i2c-N address\n", argv[0]);
		return 2;
	}
	address = strtol(argv[2], NULL, 0);
	fd = open(argv[1], O_RDWR);
	if (fd < 0)
		die(argv[1]);
	if (ioctl(fd, I2C_FUNCS, &funcs) < 0)
		die("I2C_FUNCS");
	if (funcs & I2C_FUNC_I2C)
		raw = read_i2c(fd, address, 0);
	else if (funcs & I2C_FUNC_SMBUS_READ_WORD_DATA)
		raw = read_smbus(fd, address, 0);
	else {
		fprintf(stderr, "i2ctemp: the adapter cannot read a register\n");
		return EXIT_FAILURE;
	}
	/* The upper 9 bits are the temperature, in units of 0.5 degree. */
	printf("temperature: %.1f degrees Celsius (%s)\n", (raw >> 7) * 0.5,
	       funcs & I2C_FUNC_I2C ? "I2C" : "SMBus");
	close(fd);
	return EXIT_SUCCESS;
}
