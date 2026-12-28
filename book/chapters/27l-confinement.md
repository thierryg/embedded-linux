# Containing a Compromised Service {#ch-confinement}

Suppose that the web server of the device has a defect and that somebody executes their code in it. This will happen. The question of this chapter is: *what can they do next?* Linux has many mechanisms to answer "almost nothing". They are independent and are added to one another.

Mechanism | Question it answers | Granularity
---|---|---
Users and permissions | Whose file is it? | User, group
Capabilities | Which privilege of root? | 41 pieces
Namespaces | What does it *see*? | Process group
Control groups | How much does it *use*? | Process group
seccomp | Which system calls? | Process
SELinux, AppArmor, Smack | Which program may do what to which object? | Label or path
Landlock | Which files does the program forbid *itself*? | Process, without privilege

: Mechanisms of confinement {#tbl-confine}

## Discretionary and mandatory control {#sec-dac-mac}

Traditional Unix permissions are *discretionary* (DAC): the owner of a file decides. A program started by a user has all the rights of this user, and root is not checked. In *mandatory* control (MAC), a policy written by the administrator applies to everybody, including root.

Start with the first one, it is free: one user per service, no write access to the programs, `umask 077`, `nosuid,nodev,noexec` on data partitions, access to devices by groups set by udev. The list of the programs that raise privileges must be short, and each one justified:

```
# find / -xdev \( -perm -4000 -o -perm -2000 \) -type f
# getcap -r / 2>/dev/null
```

## Capabilities {#sec-capabilities}

The privileges of root are divided into [capabilities]{.idx}: 41 in Linux 7.3, from `CAP_CHOWN` (0) to `CAP_CHECKPOINT_RESTORE` (40). Some are precise: `CAP_NET_BIND_SERVICE` (ports below 1024), `CAP_SYS_TIME`, `CAP_NET_RAW`. Others are almost root: `CAP_SYS_ADMIN`, `CAP_SYS_MODULE`, `CAP_SYS_PTRACE`, `CAP_DAC_OVERRIDE`.

Each thread has five sets:

Set | Role
---|---
Effective | What the kernel checks now
Permitted | What the thread can put in *effective*
Inheritable | What can pass through `execve()`, if the file accepts it
Bounding | Absolute limit; a removed capability cannot come back
Ambient | What passes through `execve()` to an ordinary program

: Sets of capabilities {#tbl-capsets}

Files also have capabilities, in the attribute `security.capability`. At `execve()`, for an ordinary file and a user other than root, the new permitted set is the *ambient* set; for a file with capabilities, it is `(inheritable of the process AND inheritable of the file) OR (permitted of the file AND bounding)`.

Lab 21 executes the same program, which tries three privileged operations, in several ways:

```{.sh include="21-security/caps.sh" snippet="caps"}
```

Execution | Raw socket | Host name | Write in `/var/cache`
---|---|---|---
root | allowed | allowed | allowed
`nobody` | *not permitted* | *not permitted* | *denied*
`nobody`, file with `cap_net_raw=ep` | allowed | *not permitted* | *denied*
The same, with `no_new_privs` | *not permitted* | *not permitted* | *denied*
`nobody`, ambient `CAP_NET_RAW` | allowed | *not permitted* | *denied*

: Results of `caps.sh` {#tbl-caps-results}

- The capability on the *file* gives the privilege to everybody who can execute it. It is lost at each copy, and requires a file system with extended attributes.
- [`no_new_privs`]{.idx} makes an attribute definitive: no `execve()` can any longer raise the privileges, neither setuid nor file capabilities. It should be the default in all services.
- The *ambient* set is the clean solution for a service: the file is ordinary. To put a capability in it, the process must have it in *permitted* **and** *inheritable*; no other privilege is needed.

```
# grep Cap /proc/$(pidof mpd)/status
$ capsh --decode=0000000000002000
0x0000000000002000=cap_net_raw
```

## Namespaces {#sec-namespaces}

A [namespace]{.idx} gives to a group of processes its own version of a global resource.

Type | What is private
---|---
`mnt` | Mount points: a different `/`
`pid` | Process numbers; the first one is 1
`net` | Interfaces, routes, ports, firewall
`uts` | Host name
`ipc` | System V shared memory, message queues
`user` | Users: root *inside*, nobody outside
`cgroup` | View of the control groups
`time` | Monotonic and boot clocks

: Namespaces {#tbl-namespaces}

```
$ unshare --user --map-root-user --net cat /proc/net/dev        # only lo, stopped
# unshare --uts sh -c 'hostname inside; hostname'; hostname
inside
lab
# ls -l /proc/self/ns
# nsenter --target $(pidof mpd) --mount --net sh
```

A service that does not need the network receives a namespace without an interface: it can no longer send stolen data. A container (Docker, Podman, LXC, `systemd-nspawn`) is nothing other than the sum of namespaces, cgroups, a root file system, and filters. `bubblewrap` does this for one program.

Three system calls are enough: `clone3()` creates a process in new namespaces, `unshare()` detaches the current one, `setns()` joins an existing one through a descriptor of `/proc/<pid>/ns/`.

User namespaces let an unprivileged user create the others. It is useful, but it opens to everybody code of the kernel formerly reserved for root, where defects have regularly been found: if nothing uses them, `CONFIG_USER_NS=n` or `user.max_user_namespaces=0`.

A namespace is not an authorization: a descriptor already open remains usable, and the processes share the same kernel.

## Control groups {#sec-cgroups}

[Control groups]{.idx} count and limit. Version 2 has one tree, in `/sys/fs/cgroup`; the files are the interface:

```
# mkdir /sys/fs/cgroup/player
# echo "+cpu +memory +pids" > /sys/fs/cgroup/cgroup.subtree_control
# echo 32M        > /sys/fs/cgroup/player/memory.max
# echo "20000 100000" > /sys/fs/cgroup/player/cpu.max       # 20 ms every 100 ms
# echo 16         > /sys/fs/cgroup/player/pids.max
# echo $$         > /sys/fs/cgroup/player/cgroup.procs
```

Here they serve *availability*: a memory leak stops the faulty service, not the system; `pids.max` stops a fork bomb. `memory.high` slows down before `memory.max` kills. `memory.pressure` and its neighbors (PSI) announce a shortage early.

## seccomp {#sec-seccomp}

Linux has more than 400 system calls, and a program uses about forty. Each one is a door to the code of the kernel. [seccomp]{.idx} closes the useless ones, definitively, for the thread and its children.

**Strict mode** leaves only `read`, `write`, `_exit` and `sigreturn`. It is almost unusable: in the lab, the program is killed at its first `printf()`, because the C library calls `fstat()` first.

```
$ strace ./confine strict
seccomp(SECCOMP_SET_MODE_STRICT, 0, NULL) = 0
fstat(1,  <unfinished ...>)             = ?
+++ killed by SIGKILL +++
```

**Filter mode** (since Linux 3.5) executes a small BPF program at each call. It sees the number and the arguments, but not the memory that they point to: one can filter `socket(AF_INET, …)`, not `open("/etc/shadow")`. The library [libseccomp]{.idx} writes the program:

```{.c include="21-security/confine.c" snippet="filter"}
```

The test program displays a file, then tries to launch a shell, as an attacker would do:

Mode | File displayed | Shell | Exit status
---|---|---|---
none | yes | **started** | 0
strict | no | — | 137 (`SIGKILL`)
filter, `KILL_PROCESS` | yes | killed | 159 (`SIGSYS`)
filter, `ERRNO(EPERM)` | yes | *Operation not permitted* | 0

: Results of `confine` {#tbl-seccomp-results}

- **An allow list**, never a deny list: new calls appear in each version (`openat2`, `clone3`, `io_uring`).
- `KILL_PROCESS`, not `KILL_THREAD`, which leaves a mutilated process; `ERRNO` for the calls that a library tries and can do without. `SCMP_ACT_LOG` first, to discover the list, and `strace -c -f` or `audit`.
- The list depends on the C library and the architecture: test on the target, and after each update of the library.
- Check the result of the installation. Under Docker, where a filter already exists, the strict mode fails with `EINVAL`; the first version of the lab ignored the error, and *the shell started*.
- `no_new_privs` is obligatory for an unprivileged process; `seccomp_load()` sets it.

## Linux security modules {#sec-lsm}

The LSM interface places calls in the kernel, before each sensitive operation, *after* the ordinary permissions: a module can only refuse more. Several can be active: `cat /sys/kernel/security/lsm`; the order is given by `CONFIG_LSM` or `lsm=`.

### SELinux {#sec-selinux}

[SELinux]{.idx} gives a **label** to everything: processes, files, ports. The policy says which type of process can do what to which type of object; what is not permitted is refused.

```
# ps -eZ | grep tftpd          system_u:system_r:tftpd_t:s0
# ls -Z /srv/tftp              system_u:object_r:tftpdir_t:s0
allow tftpd_t tftpdir_t:file { getattr open read };
```

`user:role:type:level`; the type is what counts almost always (*type enforcement*). The label of a process changes at `execve()` according to transition rules: it is thus that `tftpd` goes from `init_t` to `tftpd_t`. The label of a file is in `security.selinux`.

The exercise of the Bootlin course is instructive. A TFTP server runs as root and accepts the request `get /root/secret`: the classic permissions do not see anything wrong. With SELinux, the reading is refused:

```
type=AVC msg=audit(…): avc: denied { read } for pid=412 comm="tftpd" name="secret"
  scontext=system_u:system_r:tftpd_t:s0 tcontext=root:object_r:user_home_t:s0
  tclass=file permissive=0
```

The work consists in reading these messages:

Command | Use
---|---
`getenforce`, `setenforce 0` | State; *permissive*: logs without refusing
`ausearch -m avc -ts recent` | Refusals
`audit2why`, `audit2allow -M mymod` | Explains; proposes a rule, **to be read before accepting**
`restorecon -Rv /srv` | Gives back the label defined by the policy
`semanage fcontext -a -t tftpdir_t '/data/tftp(/.*)?'` | Definitive label for a new path
`chcon -t …` | Temporary label, lost at the next `restorecon`
`getsebool -a`, `setsebool -P` | Switches provided by the policy
`sesearch -A -s tftpd_t -c file` | What a type can do

: Everyday commands of SELinux {#tbl-selinux}

The order of the solutions: correct the *label*; otherwise a boolean; otherwise a rule. A `mv` keeps the label of the origin, a `cp` takes that of the destination: many refusals come from there.

The type is sufficient in most products. The fourth field serves the multi-level (MLS: `s0` to `s15`, secret and top secret) and multi-category (MCS: `c0` to `c1023`) policies: two processes of the same type but with different categories cannot touch each other. Android and the containers of Red Hat separate applications in this way.

A policy is made of modules. `sepolicy generate --init /usr/sbin/my-daemon` creates the skeleton of one: `my.te` (types and rules), `my.fc` (labels of files), `my.if` (interface for the others). Then:

```
# make -f /usr/share/selinux/devel/Makefile my.pp
# semodule -i my.pp; restorecon -Rv /usr/sbin /var/lib/my-daemon
# semodule -l
```

On an embedded system, the labels are set at the creation of the image (`setfiles` on the host; Buildroot and `meta-selinux` do it). Begin with `enforcing=0`, use *all* functions, treat the refusals, then `enforcing=1`, and `CONFIG_SECURITY_SELINUX_DEVELOP=n` in production, so that it can no longer be disabled.

### AppArmor and Smack {#sec-apparmor}

[AppArmor]{.idx} uses **paths** and one profile per program. It is easier to read and introduces no labels; on the other hand, a file reachable by two paths has two protections.

```
profile tftpd /usr/sbin/in.tftpd {
  include <abstractions/base>
  capability net_bind_service,
  capability setgid, capability setuid, capability sys_chroot,
  network inet dgram,
  /srv/tftp/** r,
}
```

`aa-complain` and `aa-enforce` change the mode, `aa-logprof` proposes rules from the logs, `apparmor_parser -r` loads.

Smack is a simplified system of labels, designed for embedded (Tizen, Automotive Grade Linux). [Landlock]{.idx} (Linux 5.13) reverses the roles: the *program* itself, without privilege, renounces everything except certain directories and ports. For an application that you write, it is the simplest means: three system calls at the beginning of `main()`.

Property | SELinux | AppArmor | Landlock
---|---|---|---
Policy written by | Integrator | Integrator | Developer of the program
Based on | Labels | Paths | Open directories
Effort | Large; reference policy of thousands of rules | One profile per service | A few lines
Covers the whole system | Yes | Services with a profile | The process itself
Usual in | Android, Red Hat | Ubuntu, Debian, SUSE | Isolated programs

: Which one to choose {#tbl-lsm-choice}

## With systemd: everything in one file {#sec-systemd-hardening}

systemd applies all these mechanisms to a service without modifying the program. This is the unit of lab 21:

```{.ini include="21-security/rawsock.service"}
```

Option | Mechanism
---|---
`DynamicUser=yes` | A temporary user; implies `ProtectSystem=strict`, `PrivateTmp`, `NoNewPrivileges`. Data in `StateDirectory=`, `CacheDirectory=`
`CapabilityBoundingSet=`, `AmbientCapabilities=` | Capabilities
`ProtectSystem=strict`, `ReadWritePaths=`, `TemporaryFileSystem=` | Mount namespace
`PrivateNetwork=yes`, `RestrictAddressFamilies=`, `IPAddressDeny=any` | Network
`PrivateDevices=yes`, `DeviceAllow=` | Devices
`SystemCallFilter=@system-service` | seccomp, with groups of calls (`systemd-analyze syscall-filter`)
`MemoryDenyWriteExecute=yes` | W^X; incompatible with programs that generate code (JIT)
`MemoryMax=`, `TasksMax=`, `CPUQuota=` | cgroups
`SELinuxContext=`, `AppArmorProfile=` | LSM

: Main options of hardening {#tbl-systemd-options}

`systemd-analyze security` gives an exposure score, even on the PC, on a unit not installed (`--offline=true`). Measured on successive versions of this unit:

Unit | Score
---|---
`ExecStart=` only | 9.4, *UNSAFE*
+ `DynamicUser=yes` | 8.2, *EXPOSED*
+ no capability, `PrivateDevices`, `SystemCallFilter=@system-service` | 3.8, *OK*
The unit above | 1.4, *OK*

: Exposure score (systemd 257) {#tbl-exposure}

The score counts options, it does not analyze the program: 1.4 does not mean "secure". Its interest is the list of what remains open, and a threshold in the continuous integration (`--threshold=30`, for 3.0).

A program killed by the filter leaves `status=31/SYS` in the journal. `SystemCallErrorNumber=EPERM` transforms the kill into an error. Several options need the kernel: `CONFIG_SECCOMP_FILTER`, `CONFIG_NAMESPACES`, `CONFIG_CGROUP_BPF`; without them, systemd *continues without the protection*, with only a message.

Without systemd: `setpriv`, `unshare`, `prlimit`, `bwrap`, or `minijail`, which is made for this in embedded systems.

::: exercises
1. In `confine.c`, remove `SCMP_SYS(fstat)` and `newfstatat`. Which call fails, and does the program show it?
2. Take a service of your product, and make its score go below 3 without breaking it. Which option required a modification of the program?
3. Write a program that uses Landlock to read only `/usr` and write only in `/tmp`, then try to open `/etc/passwd`.
4. A web server compromised in a unit such as that of the lab: write the list of what remains possible for the attacker.
:::
