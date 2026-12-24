#!/bin/bash
# update_cache.sh - copy the archives downloaded by the labs into cache/.
#
# Usage: update_cache.sh        (after the labs have been built)
# With this cache, the labs can be built again without a network, even when an
# upstream site has disappeared. cache/ is ignored by git: the archives of Linux
# and gcc are larger than what most git servers accept (100 MB per file).
. "$(dirname "$0")/../labs/env.sh"
mkdir -p "$LAB_CACHE/buildroot"
cp -uv "$DL"/*.tar.* "$LAB_CACHE/"
[ ! -d "$DL/buildroot" ] || (cd "$DL/buildroot" && find . -type f ! -name '.*' ! -name 'linux-[0-9]*' \
    -exec cp -u --parents -t "$LAB_CACHE/buildroot" {} +)
# Buildroot and lab 08 use the same Linux archive: store it once.
mkdir -p "$LAB_CACHE/buildroot/linux"
ln -sfn "../../linux-$LINUX_VERSION.tar.xz" "$LAB_CACHE/buildroot/linux/linux-$LINUX_VERSION.tar.xz"
(cd "$LAB_CACHE" && find . -type f ! -name SHA256SUMS ! -name README.md -printf '%P\0' | sort -z |
    xargs -0 sha256sum >SHA256SUMS)
du -sh "$LAB_CACHE"
