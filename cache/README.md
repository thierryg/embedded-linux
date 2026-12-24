# Local cache of the source archives

The archives of the versions compiled by the labs, so that they can be built again without a
network, even if an upstream site disappears. `labs/env.sh` looks here before it downloads, and
checks each SHA-256 sum; Buildroot uses `buildroot/` as its primary site.

| Archive | Used by |
|---|---|
| `linux-7.3.11.tar.xz` | labs 08, 11, 20, and others |
| `buildroot-2026.11.tar.xz` | labs 00 and 11 |
| `busybox-1.38.0.tar.bz2` | labs 09 and 20 |
| `uClibc-ng-1.0.60.tar.xz` | labs 00 and 11 |
| `u-boot-2026.10.tar.bz2` | labs 10, 18, 19, 20 |
| `buildroot/` | everything Buildroot downloads: gcc, binutils, libraries, tools (one directory per package) |

```sh
../scripts/update_cache.sh      # fill or refresh it from $LAB_WORK/dl
sha256sum -c SHA256SUMS         # verify it
```

**The archives are not in git** (`.gitignore`): Linux and gcc exceed 100 MB, the limit of GitHub for
one file. To share the cache, copy the directory, or use Git LFS. Elsewhere: `LAB_CACHE=/path`.
