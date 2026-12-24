# Lab 05: System V IPC

Shared memory with semaphores, a message queue with priorities, and the POSIX equivalent.

Explanations and questions: see "Lab 05" in the book.

## Files

| File | Content |
|---|---|
| `shmring.c` | System V shared memory and semaphores |
| `msgq.c` | message queue ordered by type |
| `posixipc.c` | the ring again with `shm_open()` and `sem_t` |

## Use

```sh
make deps       # once: installs the packages
make
./build/native/shmring 200000
./build/native/msgq
./build/native/posixipc 200000
ipcs
make check check-arm
```

## Expected result

Both rings print the same sum as expected; the alarm leaves the queue first.

## Notes

The kernel needs `CONFIG_SYSVIPC`.
