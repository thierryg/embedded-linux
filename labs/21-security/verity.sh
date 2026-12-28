#!/bin/sh
# verity.sh - protect a read-only file system with a hash tree, then attack it.
#
# Usage: verity.sh DIRECTORY PKI-DIRECTORY
# Everything runs in user space: "veritysetup verify" reads the image as the kernel
# target would do, without creating a device. The root hash is signed, because it is
# the only value that has to be trusted.
set -eu
mkdir -p "$1/root/etc"; pki=$(cd "$2" && pwd); cd "$1"
head -c 3000000 /dev/urandom > root/data
echo "version=1" > root/etc/release
rm -f rootfs.img hash.img
mksquashfs root rootfs.img -quiet -noappend -all-root >/dev/null

# [snippet:format]
veritysetup format --root-hash-file=roothash rootfs.img hash.img
openssl cms -sign -binary -noattr -in roothash -outform DER -out roothash.p7s \
        -signer "$pki/release.crt" -inkey "$pki/release.key"
# [/snippet]
echo "image: $(stat -c %s rootfs.img) bytes, hash tree: $(stat -c %s hash.img) bytes"

# [snippet:check]
openssl cms -verify -binary -inform DER -in roothash.p7s -content roothash \
        -CAfile "$pki/ca.crt" -purpose codesign -out /dev/null
veritysetup verify rootfs.img hash.img "$(cat roothash)" && echo "image intact"
# [/snippet]

# An attacker changes one byte of the image: the hash of the block no longer matches.
printf '\377' | dd of=rootfs.img bs=1 seek=1500000 conv=notrunc status=none
printf '\000' | dd of=rootfs.img bs=1 seek=1500001 conv=notrunc status=none
if veritysetup verify rootfs.img hash.img "$(cat roothash)" 2>&1; then exit 1; fi
# He computes a new tree, but cannot sign the new root hash.
veritysetup format --root-hash-file=roothash2 rootfs.img hash.img >/dev/null
if openssl cms -verify -binary -inform DER -in roothash.p7s -content roothash2 \
        -CAfile "$pki/ca.crt" -purpose codesign -out /dev/null 2>/dev/null
then echo "error: forged root hash accepted" >&2; exit 1; fi
echo "forged root hash refused: OK"
