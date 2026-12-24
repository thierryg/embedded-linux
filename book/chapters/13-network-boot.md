# Network Boot {#ch-network-boot}

During development the kernel and the programs change fifty times a day. Instead of writing the flash each time, the board can load everything from the host: the kernel by TFTP, and its root file system by
NFS. The program compiled a second ago is then immediately on the target; there is no size limit, so debug versions fit; and nothing is worn out.

```{.seq caption="Network boot, from the DHCP request to init" #fig-netboot}
participants: U-Boot, DHCP server, TFTP server, Linux, NFS server
U-Boot -> DHCP server: DISCOVER, REQUEST
DHCP server --> U-Boot: address, server, file name
U-Boot -> TFTP server: read Image, board.dtb
TFTP server --> U-Boot: blocks over UDP
U-Boot -> Linux: start with root=/dev/nfs ip=dhcp
Linux -> DHCP server: request again
Linux -> NFS server: mount /target
NFS server --> Linux: files, on demand
Linux: execute /sbin/init
```

## The protocols {#sec-netboot-protocols}

- **[BOOTP]{.idx}** (1985) gave an address and the name of a boot file to diskless machines. **[DHCP]{.idx}** extends it with leases and options, and uses the same ports, UDP 67 and 68.
- **[TFTP]{.idx}** is a very simple file transfer over UDP: no list of files, no password, no encryption. It is small enough for a boot loader. Use it only on a private network.
- **[NFS]{.idx}** gives access to a directory of the server as if it were local. Version 3 uses several services and ports. Version 4 uses only TCP port 2049, which is easier for firewalls and
  virtual networks.

U-Boot can also load files by HTTP (`wget`), which is faster than TFTP on long links.

## The servers {#sec-netboot-servers}

[dnsmasq]{.idx} provides DHCP and TFTP with one short file:

```{.ini include="12-network-boot/dnsmasq.conf"}
```

The NFS server of the kernel reads `/etc/exports`:

```{.sh include="12-network-boot/exports"}
```

```
# exportfs -ra                  # read the file again
# exportfs -v                   # check
$ showmount -e 192.168.1.201    # from another machine (NFS 3)
```

- `no_root_squash` is necessary: otherwise the root user of the board becomes `nobody` on the server and cannot read or change its own system files.
- Open UDP 67 and 69, and TCP 2049, in the firewall of the *private* interface only.
- Extract the root file system **as root** (`tar -xpf rootfs.tar`) so that owners and permissions are right.

::: warning
A DHCP server on the office network answers all machines, and the IT department will find you quickly. Use a dedicated network interface, directly connected to the board, and the option `interface=`.
:::

::: history
The slides configured ISC `dhcpd`, and `tftp` through `xinetd`. The ISC server is no longer maintained (its successor is Kea), and xinetd has almost disappeared. The slide on NFS listed the daemons
`portmap`, `lockd`, `rquotad`, `mountd`, and `statd` in `/etc/hosts.allow`: `portmap` became `rpcbind`, current versions of `nfs-utils` can be compiled without this file, and version 4 of the protocol
needs none of these services. NFS 2 was removed; NFS 3 over UDP is disabled by default.
:::

## The kernel side {#sec-netboot-kernel}

The driver of the network card and NFS must be built in, not modules:

```
CONFIG_IP_PNP=y
CONFIG_IP_PNP_DHCP=y
CONFIG_NFS_FS=y
CONFIG_NFS_V4=y
CONFIG_NFS_V4_2=y
CONFIG_ROOT_NFS=y
```

```
root=/dev/nfs ip=dhcp nfsroot=192.168.1.201:/data/target/rootfs,vers=4.2,tcp rw
```

The parameter `ip=` has a long form for a fixed address:

```
ip=<client>:<server>:<gateway>:<netmask>:<hostname>:<device>:<autoconf>
ip=192.168.1.101:::255.255.255.0::eth0:off
```

Error | Cause to look for
---|---
`TFTP error: 'File not found'` | Name relative to the root of the server; permissions
`T T T T` in U-Boot | No answer: firewall, wrong `serverip`, cable
`VFS: Unable to mount root fs via NFS` | Protocol version absent from the kernel, export refused, `nfsroot` misspelled
Mounted, then `Permission denied` | `no_root_squash` missing, wrong owners
Freeze after init starts | A script reconfigures `eth0`, over which the root is mounted

: Network boot problems {#tbl-netboot-errors}

The third one happened in [lab 12](#lab-12): the kernel had NFS 4 without `CONFIG_NFS_V4_2`, while the command line asked for version 4.2. The kernel tried for 100 seconds before giving up. The last one is why the
`rcS` of lab 09 does not touch `eth0` when it already has an address.

::: exercises
1. Do lab 12. While the board runs, change a file in the exported directory. Is the change visible immediately?
2. Measure the time to load the kernel with `tftpblocksize` 512, 1468, then with `wget`.
3. Capture the traffic with `tcpdump -i eth1 port 67 or port 69 or port 2049` and find each arrow of the diagram.
:::
