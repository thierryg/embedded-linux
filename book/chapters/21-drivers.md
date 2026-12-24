# Kernel Modules and Drivers {#ch-drivers}

A [kernel module]{.idx} is code loaded into the running kernel. Most modules are drivers. Programming in the kernel means other rules:

- **No C library.** The kernel has its own functions: `kmalloc()`, `pr_info()`, `strscpy()`. Headers come from `<linux/…>`.
- **No protection.** An invalid pointer stops the task, or the machine.
- **A small stack**: 16 KB on arm64, for the whole call chain.
- **No floating point.**
- **Concurrency everywhere**: other cores, interrupts, preemption.
- **No stable internal interface.** A module is compiled for one version of the kernel. The best place for a driver is the official tree, where those who change an interface adapt its users.

## The smallest module {#sec-hello-module}

```{.c include="06-kernel-module/hello.c"}
```

The makefile calls the build system of the kernel, which knows the options of this kernel:

```{.makefile include="06-kernel-module/Makefile"}
```

```
# insmod hello.ko name=board count=2     # load one file
# modprobe i2c-stub                      # by name, with its dependencies
# lsmod
# rmmod hello
$ modinfo hello.ko
```

::: history
The workshop listed three mandatory headers, among them `linux/kernel.h`, and two mandatory functions. In fact `linux/module.h` is enough for a minimal module, `MODULE_LICENSE()` is really required, and helpers such as `module_platform_driver()` often replace both functions.
:::

### The license is technical {#sec-module-license}

`MODULE_LICENSE("GPL")` is read by the loader. Without a GPL-compatible license, the kernel is marked as *tainted*, and functions exported with `EXPORT_SYMBOL_GPL()` are refused. The legal side is in [chapter 34](#ch-licenses).

If the loader answers `Invalid module format`, `dmesg` gives the reason: the module was compiled for another version or configuration (`vermagic`).

## A character driver {#sec-char-driver}

A [character device]{.idx} appears in `/dev` and implements the functions of files. The driver of the lab is a FIFO in memory, but has the structure of a real one:

![What happens around a character driver](figures/ch21-driver.pdf){#fig-driver width=95%}

```{.c include="06-kernel-module/labdev.c"}
```

Points to observe:

1. **Data from user space are not trusted.** `copy_from_user()`, `copy_to_user()`, and the functions of kfifo check the address and handle an absent page. Never dereference a `__user` pointer.
2. **Sleep correctly.** `wait_event_interruptible()` sleeps until the condition is true or a signal arrives; the condition is tested again under the lock.
3. **Return negative error codes**; the C library transforms them into `errno`.
4. **Protect with the right lock**: a mutex if the code may sleep; `spin_lock_irqsave()` if the data are shared with an interrupt handler, which can never sleep.
5. **The interface is a contract.** `labdev.h` uses types of fixed size, so a 32-bit program can speak to a 64-bit kernel.

`miscdevice` does in one call what older books do in five: `alloc_chrdev_region()`, `cdev_init()`, `cdev_add()`, `class_create()`, `device_create()`.

## A platform driver {#sec-platform-driver}

The devices of a SoC are not discovered. The kernel creates a [platform device]{.idx} for the nodes of the device tree, and calls `probe()` of the driver with a matching `compatible`.

```{.c include="14-device-tree/labblink.c"}
```

- **Managed resources** (`devm_…`) are released automatically, in reverse order, on failure and removal. Half of the errors of old drivers were in this cleaning.
- `dev_err_probe()` treats the case `-EPROBE_DEFER`: "the GPIO controller is not ready yet, try later". The kernel calls `probe()` again when a new device appears.
- `devm_gpiod_get(dev, "out", …)` reads the property `out-gpios` and applies its polarity: the driver writes *active* or *inactive*, never *high* or *low*.

For a real device the same function would also call `devm_platform_ioremap_resource()` to access its registers, then `readl()` and `writel()`, and `devm_request_threaded_irq()` for its interrupt.

## Debugging a driver {#sec-driver-debug}

Tool | Use
---|---
`dev_dbg()` + dynamic debug | `echo 'module labblink +p' > /sys/kernel/debug/dynamic_debug/control`
`/sys/kernel/debug/gpio`, `clk/`, `regulator/`, `pinctrl/` | State of the resources
ftrace, `trace-cmd` | Which functions are called, and when
`CONFIG_KASAN`, `CONFIG_PROVE_LOCKING`, `CONFIG_DEBUG_ATOMIC_SLEEP` | Detect memory errors, lock errors, sleep in the wrong place. **Use them during all the development**
`scripts/decode_stacktrace.sh` | Turns an *oops* into file names and line numbers

: Tools for driver developers {#tbl-driver-debug}

::: exercises
1. Do [lab 06](#lab-06) and [lab 14](#lab-14).
2. Remove the second test under the lock in `labdev_read()`. Write a test with two readers that shows the error.
3. Add a writable sysfs attribute `period_ms` to `labblink`.
:::
