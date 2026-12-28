#!/bin/sh
# bundle.sh - make a signed RAUC update, inspect it, and check that a forgery is refused.
#
# Usage: bundle.sh DIRECTORY PKI-DIRECTORY
set -eu
mkdir -p "$1"; pki=$(cd "$2" && pwd); cd "$1"; rm -rf content ./*.raucb; mkdir content
head -c 2000000 /dev/urandom > content/rootfs.img
# [snippet:manifest]
cat > content/manifest.raucm <<'T'
[update]
compatible=lab-board
version=2026.12-1

[bundle]
format=verity

[image.rootfs]
filename=rootfs.img
T
cat > system.conf <<T
[system]
compatible=lab-board
bootloader=noop

[keyring]
path=$pki/ca.crt
check-purpose=codesign

[slot.rootfs.0]
device=/dev/null
T
rauc bundle --cert="$pki/release.crt" --key="$pki/release.key" content update.raucb
rauc info --conf=system.conf update.raucb 2>/dev/null | grep -v '^$'
# [/snippet]

# A bundle signed by somebody else
openssl req -batch -new -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
        -subj /CN=attacker -keyout evil.key -out evil.crt 2>/dev/null
rauc bundle --cert=evil.crt --key=evil.key content evil.raucb >/dev/null 2>&1
if rauc info --conf=system.conf evil.raucb >evil.log 2>&1
then echo "error: forged bundle accepted" >&2; exit 1; fi
echo "forged bundle refused: $(grep -o 'signature verification failed.*' evil.log | head -1)"
