# Reference files

Complete configurations and logs of the systems built by the labs with the versions of `env.sh`,
to compare with yours. The labs do not read them: they start from the short, commented fragments
of their own directories.

| Path | Content |
|---|---|
| `configs/linux-arm64.config`, `linux-arm64-rt.config` | kernels of lab 08, normal and PREEMPT_RT |
| `configs/linux-lab20-x86_64.config` | x86-64 kernel of lab 20 |
| `configs/u-boot-lab*.config` | U-Boot of labs 10, 18, 19, 20 |
| `configs/busybox-lab*.config` | BusyBox of labs 09 and 20 |
| `configs/buildroot-<arch>*.config` | labs 11 and 00: Buildroot, and the kernel, BusyBox and uClibc-ng that it built |
| `configs/linux-2010-*` | the kernel configuration of 2010 after migration, and the options that no longer exist |
| `device-tree/qemu-virt.dts` | the device tree that QEMU gives to the kernel |
| `logs/<lab>*.log` | complete boot logs, explained in the chapter "The Boot Sequences of the Labs" |

```sh
diff <(grep ^CONFIG configs/linux-arm64.config) <(grep ^CONFIG "$LAB_WORK/build/kernel/.config")
```
